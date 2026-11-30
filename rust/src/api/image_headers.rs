use std::collections::BTreeMap;

use crate::extension::image_headers::{HeaderError, ImageHeaders};

pub fn image_headers_for(
    rules: &ImageHeaders,
    image_url: &str,
    overrides: &BTreeMap<String, String>,
) -> Result<BTreeMap<String, String>, HeaderError> {
    let url = url::Url::parse(image_url)
        .map_err(|_| HeaderError::InvalidImageUrl)?;
    if !matches!(url.scheme(), "http" | "https") || url.host_str().is_none() {
        return Err(HeaderError::InvalidImageUrl);
    }
    rules.resolve(&url, overrides)
}


#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn resolves_manifest_headers_for_matching_image_url() {
        let rules: ImageHeaders = serde_json::from_str(
            r#"[{"hosts":["*.example.com"],"headers":{"Referer":"https://example.com/"}}]"#,
        )
        .unwrap();

        let headers = image_headers_for(
            &rules,
            "https://img.example.com/cover.jpg",
            &BTreeMap::new(),
        )
        .unwrap();

        assert_eq!(headers.get("referer").map(String::as_str), Some("https://example.com/"));
    }

    #[test]
    fn rejects_invalid_or_unsupported_image_urls() {
        let rules = ImageHeaders::default();

        for url in ["not a url", "file:///tmp/cover.jpg", "ftp://example.com/cover.jpg"] {
            assert_eq!(
                image_headers_for(&rules, url, &BTreeMap::new()),
                Err(HeaderError::InvalidImageUrl),
                "{url}"
            );
        }
    }
}
