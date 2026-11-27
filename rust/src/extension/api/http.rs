use std::collections::HashMap;
use std::time::Duration;

use reqwest::{
    Client, ClientBuilder, Response, Url,
    header::{HeaderMap, HeaderName, HeaderValue},
    redirect::Policy,
};

use rquickjs::{Class, Ctx, Exception, JsLifetime, Object, class::Trace, function::Opt};

const REQUEST_TIMEOUT: Duration = Duration::from_secs(15);

/// Mozilla's root certificates, parsed once. They are used instead of the
/// operating system's store: on Android the platform verifier needs JNI
/// initialisation that a Rust library loaded by Flutter does not get, so
/// every HTTPS request would fail.
pub(crate) fn bundled_roots() -> Vec<reqwest::Certificate> {
    static ROOTS: std::sync::OnceLock<Vec<reqwest::Certificate>> = std::sync::OnceLock::new();

    ROOTS
        .get_or_init(|| {
            webpki_root_certs::TLS_SERVER_ROOT_CERTS
                .iter()
                .filter_map(|der| reqwest::Certificate::from_der(der.as_ref()).ok())
                .collect()
        })
        .clone()
}

/// Shared by `Http::new` and the tests (which pass their own roots).
pub(crate) fn build_client(
    headers: HeaderMap,
    roots: Vec<reqwest::Certificate>,
) -> reqwest::Result<Client> {
    ClientBuilder::new()
        .default_headers(headers)
        .timeout(REQUEST_TIMEOUT)
        .redirect(Policy::none())
        .tls_certs_only(roots)
        .build()
}

#[cfg(test)]
mod tls_tests {
    use super::*;

    use std::sync::Arc;
    use tokio::io::{AsyncReadExt, AsyncWriteExt};
    use tokio::net::TcpListener;
    use tokio_rustls::TlsAcceptor;
    use tokio_rustls::rustls::{
        ServerConfig,
        pki_types::{CertificateDer, PrivateKeyDer, PrivatePkcs8KeyDer},
    };

    /// An HTTPS server on localhost with a certificate signed by a fresh CA.
    /// Returns its URL and the CA certificate (DER).
    async fn https_server() -> (String, Vec<u8>) {
        use rcgen::{BasicConstraints, CertificateParams, IsCa, KeyPair};

        let ca_key = KeyPair::generate().unwrap();
        let mut ca_params = CertificateParams::new(Vec::<String>::new()).unwrap();
        ca_params.is_ca = IsCa::Ca(BasicConstraints::Unconstrained);
        let ca = ca_params.clone().self_signed(&ca_key).unwrap();

        let leaf_key = KeyPair::generate().unwrap();
        let leaf_params = CertificateParams::new(vec!["localhost".to_string()]).unwrap();
        let leaf = leaf_params
            .signed_by(&leaf_key, &rcgen::Issuer::new(ca_params, ca_key))
            .unwrap();

        let config = ServerConfig::builder()
            .with_no_client_auth()
            .with_single_cert(
                vec![CertificateDer::from(leaf.der().to_vec())],
                PrivateKeyDer::Pkcs8(PrivatePkcs8KeyDer::from(leaf_key.serialize_der())),
            )
            .unwrap();
        let acceptor = TlsAcceptor::from(Arc::new(config));

        let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
        let url = format!(
            "https://localhost:{}/",
            listener.local_addr().unwrap().port()
        );

        tokio::spawn(async move {
            loop {
                let (socket, _) = listener.accept().await.unwrap();
                let acceptor = acceptor.clone();

                tokio::spawn(async move {
                    let Ok(mut stream) = acceptor.accept(socket).await else {
                        return;
                    };
                    let mut buffer = [0u8; 4096];
                    let _ = stream.read(&mut buffer).await;
                    let _ = stream
                        .write_all(b"HTTP/1.1 200 OK\r\ncontent-length: 6\r\nconnection: close\r\n\r\nsecure")
                        .await;
                    let _ = stream.shutdown().await;
                });
            }
        });

        (url, ca.der().to_vec())
    }

    #[tokio::test]
    async fn https_works_with_a_trusted_root() {
        let (url, ca) = https_server().await;
        let root = reqwest::Certificate::from_der(&ca).unwrap();
        let client = build_client(HeaderMap::new(), vec![root]).unwrap();

        let body = client.get(&url).send().await.unwrap().text().await.unwrap();

        assert_eq!(body, "secure");
    }

    #[tokio::test]
    async fn https_rejects_a_certificate_from_an_unknown_authority() {
        let (url, _ca) = https_server().await;
        let client = build_client(HeaderMap::new(), bundled_roots()).unwrap();

        assert!(client.get(&url).send().await.is_err());
    }

    #[test]
    fn bundled_roots_parse() {
        assert!(bundled_roots().len() > 100, "got {}", bundled_roots().len());
    }
}
const MAX_RESPONSE_BYTES: usize = 2 * 1024 * 1024;

#[derive(Clone, Trace, JsLifetime)]
#[rquickjs::class]
pub struct Http {
    #[qjs(skip_trace)]
    base_url: Url,

    #[qjs(skip_trace)]
    client: Client,
}

#[derive(Clone, Trace, JsLifetime)]
#[rquickjs::class]
pub struct HttpResponse {
    #[qjs(get, rename = "statusCode")]
    status_code: u16,

    #[qjs(skip_trace)]
    headers: HashMap<String, String>,

    #[qjs(get)]
    text: String,
}

impl Http {
    fn js_error(ctx: &Ctx<'_>, message: impl AsRef<str>) -> rquickjs::Error {
        Exception::throw_message(ctx, message.as_ref())
    }

    fn read_string_options<'js>(
        ctx: &Ctx<'js>,
        object: &Object<'js>,
        name: &str,
    ) -> rquickjs::Result<HashMap<String, String>> {
        let options = match object.get::<_, Object<'js>>(name) {
            Ok(options) => options,
            Err(_) => return Ok(HashMap::new()),
        };

        let mut result = HashMap::new();

        for entry in options.into_iter() {
            let (key, value) = entry?;

            let key = key
                .to_string()
                .map_err(|e| Self::js_error(ctx, e.to_string()))?;

            let value = match value.get::<String>() {
                Ok(value) => value,
                Err(_) => match value.as_number() {
                    Some(number) if number.is_finite() => number.to_string(),
                    _ => {
                        return Err(Self::js_error(
                            ctx,
                            format!(
                                "Option '{name}.{key}' must be a string \
                                 or finite number"
                            ),
                        ));
                    }
                },
            };

            result.insert(key, value);
        }

        Ok(result)
    }

    fn parse_headers(
        ctx: &Ctx<'_>,
        headers: HashMap<String, String>,
    ) -> rquickjs::Result<HeaderMap> {
        let mut result = HeaderMap::new();

        for (name, value) in headers {
            let name = HeaderName::from_bytes(name.as_bytes())
                .map_err(|e| Self::js_error(ctx, e.to_string()))?;

            let value =
                HeaderValue::from_str(&value).map_err(|e| Self::js_error(ctx, e.to_string()))?;

            result.insert(name, value);
        }

        Ok(result)
    }

    fn build_url(&self, ctx: &Ctx<'_>, path: &str) -> rquickjs::Result<Url> {
        let path = path.trim_start_matches('/');

        let url = self
            .base_url
            .join(path)
            .map_err(|e| Self::js_error(ctx, e.to_string()))?;

        if url.origin() != self.base_url.origin() {
            return Err(Self::js_error(
                ctx,
                "HTTP request destination differs from the configured origin",
            ));
        }

        if !matches!(url.scheme(), "http" | "https") {
            return Err(Self::js_error(
                ctx,
                "Only HTTP and HTTPS requests are supported",
            ));
        }

        Ok(url)
    }

    async fn make_response<'js>(
        ctx: Ctx<'js>,
        response: Response,
    ) -> rquickjs::Result<Class<'js, HttpResponse>> {
        let status_code = response.status().as_u16();

        let mut headers = HashMap::new();

        for (name, value) in response.headers() {
            if let Ok(value) = value.to_str() {
                headers.insert(name.to_string(), value.to_string());
            }
        }

        if response
            .content_length()
            .is_some_and(|length| length > MAX_RESPONSE_BYTES as u64)
        {
            return Err(Self::js_error(
                &ctx,
                "HTTP response exceeds the configured size limit",
            ));
        }

        let mut response = response;
        let mut body = Vec::new();

        while let Some(chunk) = response
            .chunk()
            .await
            .map_err(|e| Self::js_error(&ctx, e.to_string()))?
        {
            if body.len() + chunk.len() > MAX_RESPONSE_BYTES {
                return Err(Self::js_error(
                    &ctx,
                    "HTTP response exceeds the configured size limit",
                ));
            }

            body.extend_from_slice(&chunk);
        }

        let text = String::from_utf8(body).map_err(|e| Self::js_error(&ctx, e.to_string()))?;

        Class::instance(
            ctx,
            HttpResponse {
                status_code,
                headers,
                text,
            },
        )
    }
}

#[rquickjs::methods]
impl Http {
    #[qjs(constructor)]
    pub fn new<'js>(
        ctx: Ctx<'js>,
        base_url: String,
        options: Opt<Option<Object<'js>>>,
    ) -> rquickjs::Result<Self> {
        let mut base_url =
            Url::parse(&base_url).map_err(|e| Self::js_error(&ctx, e.to_string()))?;

        if !matches!(base_url.scheme(), "http" | "https")
            || base_url.host().is_none()
            || !base_url.username().is_empty()
            || base_url.password().is_some()
        {
            return Err(Self::js_error(
                &ctx,
                "The base URL must be an HTTP or HTTPS URL without credentials",
            ));
        }

        let origin = base_url.origin().ascii_serialization();

        if !crate::extension::runtime::origin_allowed(&ctx, &origin) {
            return Err(Self::js_error(
                &ctx,
                format!("Origin '{origin}' is not listed in the extension's allowed_origins"),
            ));
        }

        if !base_url.path().ends_with('/') {
            let path = format!("{}/", base_url.path());
            base_url.set_path(&path);
        }

        let mut default_headers = HeaderMap::new();

        if let Some(options) = options.0.flatten() {
            let headers = Self::read_string_options(&ctx, &options, "headers")?;

            default_headers = Self::parse_headers(&ctx, headers)?;
        }

        let client = build_client(default_headers, bundled_roots())
            .map_err(|e| Self::js_error(&ctx, e.to_string()))?;

        Ok(Self { base_url, client })
    }

    pub async fn get<'js>(
        &self,
        ctx: Ctx<'js>,
        path: String,
        options: Opt<Option<Object<'js>>>,
    ) -> rquickjs::Result<Class<'js, HttpResponse>> {
        let url = self.build_url(&ctx, &path)?;
        let mut request = self.client.get(url);

        if let Some(options) = options.0.flatten() {
            let query = Self::read_string_options(&ctx, &options, "query")?;

            if !query.is_empty() {
                request = request.query(&query);
            }

            let headers = Self::read_string_options(&ctx, &options, "headers")?;

            for (name, value) in Self::parse_headers(&ctx, headers)? {
                if let Some(header_name) = name {
                    request = request.header(header_name, value);
                }
            }
        }

        let response = request
            .send()
            .await
            .map_err(|e| Self::js_error(&ctx, e.to_string()))?;

        Self::make_response(ctx, response).await
    }

    pub async fn post<'js>(
        &self,
        ctx: Ctx<'js>,
        path: String,
        json_body: String,
        options: Opt<Option<Object<'js>>>,
    ) -> rquickjs::Result<Class<'js, HttpResponse>> {
        let url = self.build_url(&ctx, &path)?;

        let json: serde_json::Value =
            serde_json::from_str(&json_body).map_err(|e| Self::js_error(&ctx, e.to_string()))?;

        let mut request = self
            .client
            .post(url)
            .header("Content-Type", "application/json")
            .json(&json);

        if let Some(options) = options.0.flatten() {
            let headers = Self::read_string_options(&ctx, &options, "headers")?;

            for (name, value) in Self::parse_headers(&ctx, headers)? {
                if let Some(header_name) = name {
                    request = request.header(header_name, value);
                }
            }
        }

        let response = request
            .send()
            .await
            .map_err(|e| Self::js_error(&ctx, e.to_string()))?;

        Self::make_response(ctx, response).await
    }

    /// POST with an `application/x-www-form-urlencoded` body, which is what
    /// classic server-rendered sites (for example WordPress `admin-ajax.php`)
    /// expect. Options: `{ form: {...}, headers: {...} }`.
    #[qjs(rename = "postForm")]
    pub async fn post_form<'js>(
        &self,
        ctx: Ctx<'js>,
        path: String,
        options: Opt<Option<Object<'js>>>,
    ) -> rquickjs::Result<Class<'js, HttpResponse>> {
        let url = self.build_url(&ctx, &path)?;
        let mut request = self.client.post(url);

        if let Some(options) = options.0.flatten() {
            let form = Self::read_string_options(&ctx, &options, "form")?;

            request = request.form(&form);

            let headers = Self::read_string_options(&ctx, &options, "headers")?;

            for (name, value) in Self::parse_headers(&ctx, headers)? {
                if let Some(header_name) = name {
                    request = request.header(header_name, value);
                }
            }
        } else {
            request = request.form(&HashMap::<String, String>::new());
        }

        let response = request
            .send()
            .await
            .map_err(|e| Self::js_error(&ctx, e.to_string()))?;

        Self::make_response(ctx, response).await
    }
}

#[rquickjs::methods]
impl HttpResponse {
    #[qjs(get, rename = "headers")]
    pub fn get_headers<'js>(&self, ctx: Ctx<'js>) -> rquickjs::Result<Object<'js>> {
        let object = Object::new(ctx)?;

        for (name, value) in &self.headers {
            object.set(name.as_str(), value.as_str())?;
        }

        Ok(object)
    }

    #[qjs(get, rename = "ok")]
    pub fn is_ok(&self) -> bool {
        (200..300).contains(&self.status_code)
    }
}
