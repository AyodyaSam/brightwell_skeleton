-- Q1. Where and when did Brightwell go out of stock, has it recovered,
--     and what did shoppers see instead?

-- Out-of-stock rate by brand and retailer (over days recorded)
CREATE OR REPLACE TABLE q1_oos_by_retailer AS
SELECT brand, retailer,
       COUNT(*)                                       AS days_recorded,
       COUNT(*) FILTER (WHERE is_oos)                 AS oos_days,
       ROUND(100.0 * COUNT(*) FILTER (WHERE is_oos) / COUNT(*), 1) AS oos_pct
FROM stg_history
GROUP BY ALL;

-- Weekly out-of-stock rate by brand (recovery view)
CREATE OR REPLACE TABLE q1_oos_weekly AS
SELECT week_start, brand,
       COUNT(*)                                       AS listing_days,
       COUNT(*) FILTER (WHERE is_oos)                 AS oos_days,
       ROUND(100.0 * COUNT(*) FILTER (WHERE is_oos) / COUNT(*), 2) AS oos_pct
FROM stg_history
GROUP BY ALL;

-- Out-of-stock episodes (consecutive days). Missing days break an episode,
-- Sainsbury's gap is flagged.
CREATE OR REPLACE TABLE q1_oos_episodes AS
WITH oos AS (
    SELECT *,
           dt - CAST(ROW_NUMBER() OVER (PARTITION BY DIM_ACCOUNT_PRODUCT_KEY ORDER BY dt) AS INTEGER) AS episode_id
    FROM stg_history
    WHERE is_oos
)
SELECT brand, product, retailer, category,
       MIN(dt)    AS started,
       MAX(dt)    AS ended,
       COUNT(*)   AS days_out,
       retailer = 'Sainsbury''s'
         AND (MAX(dt) = DATE '2026-08-21' OR MIN(dt) = DATE '2026-08-25') AS touches_data_gap
FROM oos
GROUP BY brand, product, retailer, category, DIM_ACCOUNT_PRODUCT_KEY, episode_id;

-- What shoppers saw instead: for every day a Brightwell product was out of
-- stock, find the matching competitor product (same type and pack size) at the
-- same retailer on the same day, and check whether it was in stock and at
-- what price. Compared with Brightwell's usual in-stock price, this shows how
-- easy it was for a shopper to switch.
CREATE OR REPLACE TABLE q1_oos_alternatives AS
WITH bw_oos AS (
    SELECT h.*, s.segment
    FROM stg_history h
    JOIN stg_segments s USING (product)
    WHERE h.brand = 'Brightwell' AND h.is_oos
),
comp AS (
    SELECT h.*, s.segment
    FROM stg_history h
    JOIN stg_segments s USING (product)
    WHERE h.brand <> 'Brightwell'
),
bw_usual AS (
    SELECT DIM_ACCOUNT_PRODUCT_KEY, ROUND(MEDIAN(effective_price), 2) AS brightwell_usual_price
    FROM stg_history
    WHERE brand = 'Brightwell' AND NOT is_oos
    GROUP BY ALL
),
comp_usual AS (
    SELECT DIM_ACCOUNT_PRODUCT_KEY, ROUND(MEDIAN(effective_price), 2) AS competitor_usual_price
    FROM stg_history
    WHERE brand <> 'Brightwell' AND NOT is_oos
    GROUP BY ALL
)
SELECT b.product, b.retailer, c.brand AS competitor,
       COUNT(*)                                       AS brightwell_oos_days,
       COUNT(*) FILTER (WHERE NOT c.is_oos)           AS competitor_in_stock_days,
       ROUND(MEDIAN(c.effective_price), 2) AS competitor_price_oos_days,
       u.brightwell_usual_price,
       cu.competitor_usual_price,
       COUNT(*) FILTER (WHERE c.promotion_price IS NOT NULL) AS competitor_on_promo_days
FROM bw_oos b
JOIN bw_usual u USING (DIM_ACCOUNT_PRODUCT_KEY)
JOIN comp c
  ON c.segment  = b.segment
 AND c.retailer = b.retailer
 AND c.dt       = b.dt
JOIN comp_usual cu ON cu.DIM_ACCOUNT_PRODUCT_KEY = c.DIM_ACCOUNT_PRODUCT_KEY
GROUP BY ALL;

CREATE OR REPLACE TABLE q1_amazon_buy_box_when_oos AS
SELECT product,
       COUNT(*)                                        AS oos_days,
       COUNT(*) FILTER (WHERE first_party_won_buy_box) AS amazon_won_buy_box,
       COUNT(*) FILTER (WHERE third_party_seller IS NOT NULL) AS third_party_seller_days,
       string_agg(DISTINCT third_party_seller, ', ')   AS third_party_sellers
FROM stg_history
WHERE brand = 'Brightwell' AND retailer = 'Amazon UK' AND is_oos
GROUP BY ALL;
