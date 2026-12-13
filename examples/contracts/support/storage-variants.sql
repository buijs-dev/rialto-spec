CREATE TABLE unit (
    id UUID PRIMARY KEY,
    kind TEXT NOT NULL
);

CREATE TABLE pallet (
    id UUID PRIMARY KEY REFERENCES unit(id)
);

CREATE TABLE seal (
    id UUID PRIMARY KEY,
    unit_id UUID NOT NULL REFERENCES unit(id)
);
