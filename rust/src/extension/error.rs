use crate::extension::manifest::Capability;

/// Every failure the extension system can report.
///
/// All payloads are plain strings so the type is cheap to clone and easy to
/// mirror in other languages (for example through flutter-rust-bridge).
#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum Error {
    #[error("extension '{0}' is not installed")]
    NotFound(String),

    #[error("extension '{0}' is disabled")]
    Disabled(String),

    #[error("extension '{id}' does not declare the '{capability}' capability")]
    Unsupported { id: String, capability: Capability },

    #[error("invalid package: {0}")]
    Package(String),

    #[error("invalid manifest: {0}")]
    Manifest(String),

    #[error("i/o error: {0}")]
    Io(String),

    /// The manifest declares a capability the script does not export as a
    /// function.
    #[error("capability '{0}' is declared in the manifest but not exported by the script")]
    MissingExport(Capability),

    /// The script threw, rejected, failed to load, or hit a resource limit.
    #[error("script error: {0}")]
    Script(String),

    /// The call ran past its deadline. The extension's runtime is discarded
    /// and recreated on the next call.
    #[error("the extension did not finish in time")]
    Timeout,

    #[error("the extension returned an invalid result: {0}")]
    InvalidResult(String),

    /// The extension's runtime stopped while the call was queued.
    #[error("the extension runtime stopped unexpectedly")]
    WorkerStopped,

    /// A download failed: no connection, TLS problem, bad HTTP status, too
    /// large, or too slow.
    #[error("network error: {0}")]
    Network(String),

    /// The catalog could not be read, or does not have the expected shape.
    #[error("invalid catalog: {0}")]
    Catalog(String),

    /// The downloaded package is not the one the catalog promised.
    #[error("the downloaded package does not match the catalog checksum")]
    ChecksumMismatch,

    /// The extension targets an API version this app does not support.
    #[error(
        "extension '{id}' needs extension API version {api_version}, which this app does not support"
    )]
    Incompatible { id: String, api_version: u32 },

    /// A JavaScript engine job execution error
    #[error("job error: {0}")]
    Job(String),
}

impl From<rquickjs::Error> for Error {
    fn from(error: rquickjs::Error) -> Self {
        Self::Script(format!("{error:?}"))
    }
}

impl From<rquickjs::JobError> for Error {
    fn from(error: rquickjs::JobError) -> Self {
        Self::Job(format!("{error:?}"))
    }
}

impl From<rquickjs::CaughtError<'_>> for Error {
    fn from(error: rquickjs::CaughtError) -> Self {
        Self::Script(format!("{error:?}"))
    }
}

impl From<std::io::Error> for Error {
    fn from(error: std::io::Error) -> Self {
        Self::Io(error.to_string())
    }
}

pub type Result<T, E = Error> = std::result::Result<T, E>;
