-- The Campux Retail catalogue. Seeded on first boot; ON CONFLICT makes it safe
-- to re-run. Campux Retail is the fictional company the CAMPUX bootcamp builds
-- for throughout the course — this is the storefront you ship at the end.

INSERT INTO products (sku, name, blurb, price_cents, badge, stock) VALUES
    ('CR-DECK-01', 'Deckhand Hoodie', 'Heavyweight cotton, salt-washed. Built for cold server rooms and colder mornings.', 5800, 'Bestseller', 120),
    ('CR-MUG-01',  'Captain''s Enamel Mug', 'Twelve ounces of chipped-enamel charm. Holds coffee, holds up.', 1800, NULL, 300),
    ('CR-CAP-01',  'Keelhaul Cap', 'Six-panel, curved brim, embroidered anchor. One size, adjustable.', 2400, NULL, 210),
    ('CR-TOTE-01', 'Cargo Tote', 'Waxed canvas, leather handles. Carries a laptop, lunch, and a grudge.', 3200, NULL, 95),
    ('CR-SOCK-01', 'Portside Socks (3-pack)', 'Merino blend, reinforced heel. Navy, slate, and rope.', 1600, 'New', 400),
    ('CR-BOTL-01', 'Tidewater Bottle', 'Insulated steel, 24oz. Keeps cold cold through the longest incident.', 2800, NULL, 150),
    ('CR-NOTE-01', 'Logbook Notebook', 'Dotted, lay-flat binding, 192 pages. For runbooks and grocery lists alike.', 1400, NULL, 260),
    ('CR-TEE-01',  'Anchor Tee', 'Ringspun cotton, screen-printed anchor. Wears in, never out.', 2600, 'Bestseller', 180)
ON CONFLICT (sku) DO NOTHING;
