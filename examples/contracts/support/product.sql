CREATE TABLE product (
    id UUID PRIMARY KEY,
    edition TEXT,
    version INTEGER NOT NULL DEFAULT 1
);
