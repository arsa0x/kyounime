CREATE TABLE IF NOT EXISTS content_progress (
    id INTEGER PRIMARY KEY AUTO_INCREMENT,
    content_kind TEXT NOT NULL,
    extension_id TEXT NOT NULL,
    content_id TEXT NOT NULL,
    entry_id TEXT NOT NULL,
    content_title TEXT NOT NULL DEFAULT '',
    entry_title TEXT NOT NULL DEFAULT '',
    position_ms INTEGER NOT NULL DEFAULT 0,
    duration_ms INTEGER NOT NULL DEFAULT 0,
    scroll_offset DOUBLE NOT NULL DEFAULT 0,
    is_completed INTEGER NOT NULL DEFAULT 0,
    updated_at TEXT NOT NULL,
    UNIQUE (content_kind, extension_id, content_id, entry_id)
);
