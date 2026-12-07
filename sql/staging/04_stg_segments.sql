-- Head-to-head comparison groups for question 3.
-- Each competitor product has a Brightwell equivalent of the same pack size,
-- so prices can be compared directly without converting to price per unit.
--
-- Assumption: in Bathroom, Brightwell has two 500ml products. The Bathroom
-- Mousse is matched as the closest like-for-like (foam / bathroom cleaner).

CREATE OR REPLACE VIEW stg_segments AS
SELECT * FROM (VALUES
    ('Bathroom cleaner 500ml',    'Brightwell Bathroom Mousse 500ml'),
    ('Bathroom cleaner 500ml',    'PureHome Bathroom Cleaner 500ml'),
    ('Bathroom cleaner 500ml',    'Sparkle & Co Bathroom Foam 500ml'),
    ('Floor cleaner 1L',          'Brightwell Floor Cleaner 1L'),
    ('Floor cleaner 1L',          'PureHome Floor Cleaner 1L'),
    ('Floor cleaner 1L',          'Sparkle & Co Floor Cleaner 1L'),
    ('Dishwasher tabs 40pk',      'Brightwell Dishwasher Tabs 40pk'),
    ('Dishwasher tabs 40pk',      'PureHome Dishwasher Tabs 40pk'),
    ('Dishwasher tabs 40pk',      'Sparkle & Co Dishwasher Tabs 40pk'),
    ('Laundry pods 30pk',         'Brightwell Laundry Pods 30pk'),
    ('Laundry pods 30pk',         'PureHome Laundry Pods 30pk'),
    ('Laundry pods 30pk',         'Sparkle & Co Laundry Pods 30pk'),
    ('Multi-surface spray 750ml', 'Brightwell Multi-Surface Spray 750ml'),
    ('Multi-surface spray 750ml', 'PureHome Eco Surface Spray 750ml'),
    ('Multi-surface spray 750ml', 'Sparkle & Co Multi-Surface Spray 750ml')
) t(segment, product);
