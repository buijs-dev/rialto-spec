CREATE TABLE app.orders (
    id UUID PRIMARY KEY,
    note TEXT
);
CREATE TABLE audit.orders (
    id UUID PRIMARY KEY,
    changed_at TIMESTAMP WITH TIME ZONE NOT NULL
);
CREATE TABLE app.customer (
    id UUID PRIMARY KEY,
    name TEXT NOT NULL
);
CREATE TABLE audit.customer (
    id UUID PRIMARY KEY
);
ALTER TABLE audit.customer ADD COLUMN changed_at TIMESTAMP WITH TIME ZONE;
DROP TABLE audit.customer;
