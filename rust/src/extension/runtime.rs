use std::sync::Arc;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::time::{Duration, Instant};

use rquickjs::{AsyncContext, AsyncRuntime, Ctx, JsLifetime, Promise, Value};

use crate::extension;
use crate::extension::manifest::origin_matches;
use crate::extension::{
    Result,
    api::{
        html::{Document, Element},
        http::Http,
    },
};

/// Limits and permissions for one JavaScript runtime.
#[derive(Debug, Clone)]
pub struct RuntimeConfig {
    /// Hard cap on the memory the script may allocate.
    pub memory_limit: usize,
    /// Native stack the engine may use (guards against runaway recursion).
    pub max_stack_size: usize,
    /// Origins `new Http(...)` may target, normalized as `scheme://host[:port]`
    /// or `https://*.domain` (see [`crate::manifest::normalize_origin`]). Empty means no network.
    pub allowed_origins: Vec<String>,
}

impl Default for RuntimeConfig {
    fn default() -> Self {
        Self {
            memory_limit: 64 * 1024 * 1024,
            max_stack_size: 256 * 1024,
            allowed_origins: Vec::new(),
        }
    }
}

/// What the host lets scripts do, stored as context userdata so host objects
/// like `Http` can consult it.
#[derive(JsLifetime)]
struct HostPolicy {
    allowed_origins: Vec<String>,
}

/// Whether `origin` (as produced by `Url::origin().ascii_serialization()`) is
/// allowed. Fails closed: a context without a policy allows nothing.
pub(crate) fn origin_allowed(ctx: &Ctx<'_>, origin: &str) -> bool {
    ctx.userdata::<HostPolicy>()
        .is_some_and(|policy| origin_matches(&policy.allowed_origins, origin))
}

/// Interrupts a script that runs past its deadline.
///
/// The engine polls the interrupt handler while executing JavaScript, so this
/// stops `while (true) {}`. Time spent waiting on I/O is not covered; callers
/// wrap those waits in their own timeout.
#[derive(Clone)]
struct Watchdog {
    start: Instant,
    /// Nanoseconds since `start` after which to interrupt; 0 means disarmed.
    deadline: Arc<AtomicU64>,
    tripped: Arc<AtomicBool>,
}

impl Watchdog {
    fn new() -> Self {
        Self {
            start: Instant::now(),
            deadline: Arc::new(AtomicU64::new(0)),
            tripped: Arc::new(AtomicBool::new(false)),
        }
    }

    fn handler(&self) -> impl FnMut() -> bool + 'static {
        let (start, deadline, tripped) = (self.start, self.deadline.clone(), self.tripped.clone());

        move || {
            let limit = deadline.load(Ordering::Relaxed);

            if limit != 0 && start.elapsed().as_nanos() as u64 > limit {
                tripped.store(true, Ordering::Relaxed);
                true
            } else {
                false
            }
        }
    }
}

pub struct JavascriptRuntime {
    pub runtime: AsyncRuntime,
    pub context: AsyncContext,
    watchdog: Watchdog,
}

impl JavascriptRuntime {
    /// A runtime with default limits and no network access.
    pub async fn new() -> Result<Self> {
        Self::with_config(RuntimeConfig::default()).await
    }

    pub async fn with_config(config: RuntimeConfig) -> Result<Self> {
        let runtime = AsyncRuntime::new()?;
        runtime.set_max_stack_size(config.max_stack_size).await;
        runtime.set_memory_limit(config.memory_limit).await;

        let watchdog = Watchdog::new();
        runtime
            .set_interrupt_handler(Some(Box::new(watchdog.handler())))
            .await;

        let context = AsyncContext::full(&runtime).await?;
        let allowed_origins = config.allowed_origins;

        context
            .async_with(async |ctx| -> Result<()> {
                ctx.store_userdata(HostPolicy { allowed_origins })
                    .map_err(|_| rquickjs::Error::Unknown)?;

                let globals = ctx.globals();

                rquickjs::Class::<Http>::define(&globals)?;
                rquickjs::Class::<Document>::define(&globals)?;

                // Elements are only created by the host, but their prototype
                // must exist before the first one is instantiated.
                rquickjs::Class::<Element>::prototype(&ctx)?;

                Ok(())
            })
            .await
            .map_err(|err| extension::Error::from(err))??;

        Ok(Self {
            runtime,
            context,
            watchdog,
        })
    }

    /// Interrupt any script still running JavaScript after `timeout`.
    /// Pair every call with [`disarm`](Self::disarm).
    pub fn arm(&self, timeout: Duration) {
        self.watchdog.tripped.store(false, Ordering::Relaxed);

        let deadline = self.watchdog.start.elapsed() + timeout;

        // `max(1)` keeps a zero deadline from meaning "disarmed".
        self.watchdog
            .deadline
            .store((deadline.as_nanos() as u64).max(1), Ordering::Relaxed);
    }

    /// Stop the watchdog. Returns `true` if it interrupted a script since
    /// the last [`arm`](Self::arm).
    pub fn disarm(&self) -> bool {
        self.watchdog.deadline.store(0, Ordering::Relaxed);
        self.watchdog.tripped.swap(false, Ordering::Relaxed)
    }

    /// Evaluate a script whose result is a JavaScript Promise.
    ///
    /// The promise is awaited, and a rejected promise is returned as an error.
    pub async fn run_script(&self, script: &str) -> Result<()> {
        self.context
            .async_with(async |ctx| -> Result<()> {
                let promise: Promise = ctx.eval(script).map_err(|err| {
                    extension::Error::Script(
                        rquickjs::CaughtError::from_error(&ctx, err).to_string(),
                    )
                })?;

                let _result: Value = promise.into_future().await.map_err(|err| {
                    extension::Error::Script(
                        rquickjs::CaughtError::from_error(&ctx, err).to_string(),
                    )
                })?;

                Ok(())
            })
            .await??;

        self.runtime.idle().await?;

        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[tokio::test]
    async fn watchdog_interrupts_infinite_loops() {
        let runtime = JavascriptRuntime::new().await.unwrap();

        runtime.arm(Duration::from_millis(200));
        let started = Instant::now();

        let result = runtime
            .run_script("(async () => { while (true) {} })()")
            .await;

        assert!(result.is_err());
        assert!(runtime.disarm(), "the watchdog should report it tripped");
        assert!(started.elapsed() < Duration::from_secs(5));

        // Disarmed and reset: ordinary scripts run normally again.
        runtime
            .run_script("(async () => { let n = 0; for (let i = 0; i < 1e5; i++) n += i; })()")
            .await
            .unwrap();
        assert!(!runtime.disarm());
    }

    #[tokio::test]
    async fn http_is_limited_to_allowed_origins() {
        let config = RuntimeConfig {
            allowed_origins: vec!["https://example.com".into()],
            ..RuntimeConfig::default()
        };
        let runtime = JavascriptRuntime::with_config(config).await.unwrap();

        runtime
            .run_script(
                r#"(async () => {
                    new Http("https://example.com");
                    new Http("https://example.com:443/some/path");
                    for (const url of ["https://evil.test", "http://example.com",
                                       "https://example.com:8443", "https://sub.example.com"]) {
                        let blocked = false;
                        try { new Http(url); } catch (e) {
                            blocked = String(e.message).includes("allowed_origins");
                        }
                        if (!blocked) throw new Error("should be blocked: " + url);
                    }
                })()"#,
            )
            .await
            .unwrap();
    }

    #[tokio::test]
    async fn wildcard_origins_are_enforced_by_http() {
        let config = RuntimeConfig {
            allowed_origins: vec!["https://*.player.test".into()],
            ..RuntimeConfig::default()
        };
        let runtime = JavascriptRuntime::with_config(config).await.unwrap();

        runtime
            .run_script(
                r#"(async () => {
                    new Http("https://s1.player.test/embed/abc");
                    for (const url of ["http://s1.player.test", "https://player.test",
                                       "https://s1.player.test:8443", "https://evil.test"]) {
                        let blocked = false;
                        try { new Http(url); } catch (e) {
                            blocked = String(e.message).includes("allowed_origins");
                        }
                        if (!blocked) throw new Error("should be blocked: " + url);
                    }
                })()"#,
            )
            .await
            .unwrap();
    }

    #[tokio::test]
    async fn default_runtime_has_no_network_access() {
        let runtime = JavascriptRuntime::new().await.unwrap();

        let result = runtime
            .run_script(r#"(async () => { new Http("https://example.com"); })()"#)
            .await;

        assert!(result.is_err());
    }

    #[tokio::test]
    async fn memory_limit_is_enforced() {
        let config = RuntimeConfig {
            memory_limit: 8 * 1024 * 1024,
            ..RuntimeConfig::default()
        };
        let runtime = JavascriptRuntime::with_config(config).await.unwrap();

        let result = runtime
            .run_script(
                r#"(async () => { const a = []; while (true) a.push("x".repeat(1e6) + a.length); })()"#,
            )
            .await;

        assert!(result.is_err());
    }
}
