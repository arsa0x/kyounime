CREATE TABLE preferences (
    id INTEGER PRIMARY KEY AUTO_INCREMENT,
    preference_key TEXT NOT NULL UNIQUE,
    value TEXT NOT NULL
);
