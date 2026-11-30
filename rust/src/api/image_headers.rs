use std::collections::BTreeMap;

use crate::extension::image_headers::{HeaderError, ImageHeaders};

pub fn image_headers_for(
    rules: &ImageHeaders,
    image_url: &str,
    overrides: &BTreeMap<String, String>,
) -> Result<BTreeMap<String, String>, HeaderError> {
    let Ok(url) = url::Url::parse(image_url) else {
        return Ok(BTreeMap::new());
    };
    rules.resolve(&url, overrides)
}
