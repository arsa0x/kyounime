//! HTTP plumbing shared by media resolvers: the client, its redirect policy,
//! a bounded body reader, and the header allow-list for embed requests.
//!
//! These rules apply to every resolver, so a provider implementation cannot
//! opt out of them by accident.

use std::{collections::BTreeMap, time::Duration};

use reqwest::{Client, Response, Url, redirect::Policy};
use url::Host;

use super::types::MediaResolveError;

/// Largest embed page a resolver may read (same limit as extension `Http`).
pub(crate) const MAX_PAGE_BYTES: usize = 2 * 1024 * 1024;

const MAX_REDIRECTS: usize = 5;
const CONNECT_TIMEOUT: Duration = Duration::from_secs(10);
const REQUEST_TIMEOUT: Duration = Duration::from_secs(20);

/// Request headers from the source extension that may reach an embed page.
///
/// Anything else (`cookie`, `authorization`, custom tokens) belongs to the
/// source site, not to the embed provider, and is dropped.
const FORWARDED_HEADERS: [&str; 4] = ["referer", "origin", "user-agent", "accept-language"];

/// Builds the client used by built-in resolvers.
///
/// Bundled roots, like the rest of the engine: the platform verifier needs JNI
/// setup that a Rust library inside a Flutter app lacks.
pub(crate) fn build_client() -> Result<Client, reqwest::Error> {
    Client::builder()
        .connect_timeout(CONNECT_TIMEOUT)
        .timeout(REQUEST_TIMEOUT)
        .redirect(Policy::custom(|attempt| {
            match redirect_verdict(attempt.url(), attempt.previous().len()) {
                Ok(()) => attempt.follow(),
                Err(reason) => attempt.error(reason),
            }
        }))
        .tls_certs_only(crate::extension::api::http::bundled_roots())
        .build()
}

/// Decides whether a redirect may be followed. `followed` is the number of
/// redirects already followed for this request.
///
/// Only https targets with a real domain name are allowed, so an embed page
/// cannot bounce the app to plain http, to an IP literal, or to a local name.
/// (A public name that resolves to a private address is not caught here.)
pub(crate) fn redirect_verdict(target: &Url, followed: usize) -> Result<(), &'static str> {
    if followed >= MAX_REDIRECTS {
        return Err("too many redirects");
    }

    if target.scheme() != "https" {
        return Err("redirect to a non-https address");
    }

    match target.host() {
        Some(Host::Domain(domain)) if !is_local_name(domain) => Ok(()),
        _ => Err("redirect to a local or numeric address"),
    }
}

fn is_local_name(domain: &str) -> bool {
    let domain = domain.trim_end_matches('.').to_ascii_lowercase();

    domain == "localhost" || domain.ends_with(".localhost") || domain.ends_with(".local")
}

/// Keeps only the headers an embed page legitimately needs. Names are
/// lower-cased so the result is deterministic.
pub(crate) fn forwardable_headers(source: &BTreeMap<String, String>) -> BTreeMap<String, String> {
    source
        .iter()
        .filter_map(|(name, value)| {
            let name = name.to_ascii_lowercase();
            FORWARDED_HEADERS
                .contains(&name.as_str())
                .then(|| (name, value.clone()))
        })
        .collect()
}

/// Reads a response body as text, refusing anything larger than `limit`
/// bytes. The limit applies to the decoded body, so a compressed response
/// cannot expand past it.
///
/// Invalid UTF-8 is replaced rather than rejected: embed pages are searched
/// for URLs, not displayed.
pub(crate) async fn read_text_limited(
    mut response: Response,
    limit: usize,
) -> Result<String, MediaResolveError> {
    let too_large = || MediaResolveError::Request(format!("response is larger than {limit} bytes"));

    if response
        .content_length()
        .is_some_and(|length| length > limit as u64)
    {
        return Err(too_large());
    }

    let mut body = Vec::new();

    while let Some(chunk) = response
        .chunk()
        .await
        .map_err(|error| MediaResolveError::Request(describe(&error)))?
    {
        if body.len() + chunk.len() > limit {
            return Err(too_large());
        }

        body.extend_from_slice(&chunk);
    }

    Ok(String::from_utf8_lossy(&body).into_owned())
}

/// The error plus its causes; reqwest hides the useful part (TLS, DNS, a
/// redirect refusal) in `source()`.
pub(crate) fn describe(error: &reqwest::Error) -> String {
    use std::error::Error as _;

    let mut text = error.to_string();
    let mut source = error.source();

    while let Some(cause) = source {
        text.push_str(": ");
        text.push_str(&cause.to_string());
        source = cause.source();
    }

    text
}

#[cfg(test)]
mod tests {
    use std::{
        io::{Read, Write},
        net::TcpListener,
        thread,
    };

    use super::*;

    fn url(text: &str) -> Url {
        Url::parse(text).unwrap()
    }

    #[test]
    fn redirects_to_https_domains_are_followed() {
        assert_eq!(redirect_verdict(&url("https://cdn.example/a"), 0), Ok(()));
        assert_eq!(redirect_verdict(&url("https://cdn.example/a"), 4), Ok(()));
    }

    #[test]
    fn redirects_stop_after_the_limit() {
        assert_eq!(
            redirect_verdict(&url("https://cdn.example/a"), MAX_REDIRECTS),
            Err("too many redirects")
        );
    }

    #[test]
    fn redirects_to_plain_http_are_refused() {
        assert_eq!(
            redirect_verdict(&url("http://cdn.example/a"), 0),
            Err("redirect to a non-https address")
        );
    }

    #[test]
    fn redirects_to_local_or_numeric_hosts_are_refused() {
        for target in [
            "https://127.0.0.1/a",
            "https://192.168.1.10/a",
            "https://[::1]/a",
            "https://localhost/a",
            "https://localhost./a",
            "https://app.localhost/a",
            "https://printer.local/a",
        ] {
            assert_eq!(
                redirect_verdict(&url(target), 0),
                Err("redirect to a local or numeric address"),
                "{target}"
            );
        }
    }

    #[test]
    fn only_embed_relevant_headers_are_forwarded() {
        let source = BTreeMap::from([
            ("Referer".to_string(), "https://source.example/".to_string()),
            ("origin".to_string(), "https://source.example".to_string()),
            ("USER-AGENT".to_string(), "UA".to_string()),
            ("accept-language".to_string(), "id".to_string()),
            ("Cookie".to_string(), "session=secret".to_string()),
            ("authorization".to_string(), "Bearer secret".to_string()),
            ("x-token".to_string(), "secret".to_string()),
        ]);

        assert_eq!(
            forwardable_headers(&source),
            BTreeMap::from([
                ("accept-language".to_string(), "id".to_string()),
                ("origin".to_string(), "https://source.example".to_string()),
                ("referer".to_string(), "https://source.example/".to_string()),
                ("user-agent".to_string(), "UA".to_string()),
            ])
        );
    }

    /// Serves one canned HTTP/1.1 response on a loopback port.
    fn serve_once(head: &'static str, body: Vec<u8>) -> String {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let address = listener.local_addr().unwrap();

        thread::spawn(move || {
            let Ok((mut stream, _)) = listener.accept() else {
                return;
            };
            let mut request = [0_u8; 1024];
            let _ = stream.read(&mut request);
            let _ = stream.write_all(head.as_bytes());
            let _ = stream.write_all(&body);
        });

        format!("http://{address}/")
    }

    async fn fetch(url: &str) -> Response {
        Client::new().get(url).send().await.unwrap()
    }

    #[tokio::test]
    async fn reads_a_body_within_the_limit() {
        let url = serve_once(
            "HTTP/1.1 200 OK\r\nContent-Length: 5\r\nConnection: close\r\n\r\n",
            b"hello".to_vec(),
        );

        assert_eq!(
            read_text_limited(fetch(&url).await, 10).await.unwrap(),
            "hello"
        );
    }

    #[tokio::test]
    async fn refuses_a_declared_length_over_the_limit() {
        let url = serve_once(
            "HTTP/1.1 200 OK\r\nContent-Length: 100\r\nConnection: close\r\n\r\n",
            b"short".to_vec(),
        );

        assert!(matches!(
            read_text_limited(fetch(&url).await, 10).await,
            Err(MediaResolveError::Request(message)) if message.contains("larger than 10 bytes")
        ));
    }

    #[tokio::test]
    async fn refuses_an_undeclared_body_that_grows_past_the_limit() {
        let url = serve_once(
            "HTTP/1.1 200 OK\r\nConnection: close\r\n\r\n",
            vec![b'a'; 100],
        );

        assert!(matches!(
            read_text_limited(fetch(&url).await, 10).await,
            Err(MediaResolveError::Request(message)) if message.contains("larger than 10 bytes")
        ));
    }

    #[tokio::test]
    async fn the_client_refuses_a_redirect_to_plain_http() {
        let url = serve_once(
            "HTTP/1.1 302 Found\r\nLocation: http://cdn.example/stream\r\nContent-Length: 0\r\nConnection: close\r\n\r\n",
            Vec::new(),
        );

        let error = build_client().unwrap().get(&url).send().await.unwrap_err();

        assert!(
            describe(&error).contains("non-https"),
            "{}",
            describe(&error)
        );
    }
}
