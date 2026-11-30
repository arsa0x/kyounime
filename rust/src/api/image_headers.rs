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
