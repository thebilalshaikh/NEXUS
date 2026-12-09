CREATE TABLE inventory (
    sku text PRIMARY KEY,
    available integer NOT NULL CHECK (available >= 0)
);
CREATE TABLE orders (
    id uuid PRIMARY KEY,
    sku text NOT NULL REFERENCES inventory(sku),
    quantity integer NOT NULL CHECK (quantity > 0)
);
INSERT INTO inventory VALUES ('headset', 120), ('keyboard', 80), ('monitor', 30);
