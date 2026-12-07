-- Q2. Is Brightwell priced at or above MAP, and is pricing consistent
--     across retailers?
--
-- Advertised price = effective_price (promotion price if running, else regular).
-- Breaches are split by cause, because they mean different things:
--   * regular_below_map  : the everyday shelf price itself is below MAP
--   * promo_below_map    : regular price is fine, but a promotion takes it below
-- Loyalty prices (e.g. Clubcard/Nectar) are kept separate: whether they count
-- as "advertised" is a judgement call for Brightwell.

CREATE OR REPLACE VIEW q2_map_daily AS
SELECT *,
       effective_price < map_price                            AS below_map,
       regular_price   < map_price                            AS regular_below_map,
       regular_price  >= map_price AND effective_price < map_price AS promo_below_map,
       ROUND(map_price - effective_price, 2)                  AS gap_gbp,
       ROUND(100.0 * (map_price - effective_price) / map_price, 1) AS gap_pct
FROM stg_history
WHERE brand = 'Brightwell' AND effective_price IS NOT NULL;

-- Per retailer
CREATE OR REPLACE TABLE q2_map_by_retailer AS
SELECT retailer,
       COUNT(*)                                               AS priced_days,
       COUNT(*) FILTER (WHERE below_map)                      AS days_below_map,
       ROUND(100.0 * COUNT(*) FILTER (WHERE below_map) / COUNT(*), 1) AS pct_below_map,
       COUNT(*) FILTER (WHERE regular_below_map)              AS regular_price_breaches,
       COUNT(*) FILTER (WHERE promo_below_map AND promo_type = 'Price Reduction') AS promo_breaches,
       COUNT(*) FILTER (WHERE promo_below_map AND promo_type = 'Loyalty Price')   AS loyalty_breaches,
       ROUND(AVG(gap_pct) FILTER (WHERE below_map), 1)        AS avg_gap_pct_when_below,
       ROUND(MAX(gap_pct), 1)                                 AS max_gap_pct
FROM q2_map_daily
GROUP BY ALL;

-- Per listing (find the repeat offenders)
CREATE OR REPLACE TABLE q2_map_by_listing AS
SELECT product, retailer, map_price,
       COUNT(*)                                               AS priced_days,
       COUNT(*) FILTER (WHERE below_map)                      AS days_below_map,
       ROUND(100.0 * COUNT(*) FILTER (WHERE below_map) / COUNT(*), 1) AS pct_below_map,
       COUNT(*) FILTER (WHERE regular_below_map)              AS regular_price_breaches,
       COUNT(*) FILTER (WHERE promo_below_map)                AS promo_breaches,
       ROUND(AVG(gap_pct) FILTER (WHERE below_map), 1)        AS avg_gap_pct_when_below,
       ROUND(MIN(effective_price), 2)                         AS lowest_price_seen,
       COUNT(*) FILTER (WHERE below_map AND third_party_seller IS NOT NULL) AS below_map_with_third_party
FROM q2_map_daily
GROUP BY ALL
HAVING COUNT(*) FILTER (WHERE below_map) > 0;

-- Weekly breach rate by retailer (is it getting worse?)
CREATE OR REPLACE TABLE q2_map_weekly AS
SELECT week_start, retailer,
       ROUND(100.0 * COUNT(*) FILTER (WHERE below_map) / COUNT(*), 1) AS pct_below_map
FROM q2_map_daily
GROUP BY ALL;

-- Price consistency: for each product and day, how far apart are the
-- retailers' prices, and which retailer is cheapest?
CREATE OR REPLACE TABLE q2_price_spread AS
WITH daily AS (
    SELECT product, dt,
           COUNT(*)                         AS retailers_priced,
           MIN(effective_price)             AS min_price,
           MAX(effective_price)             AS max_price,
           arg_min(retailer, effective_price) AS cheapest_retailer
    FROM stg_history
    WHERE brand = 'Brightwell' AND effective_price IS NOT NULL
    GROUP BY ALL
    HAVING COUNT(*) >= 2
)
SELECT product,
       ROUND(AVG(100.0 * (max_price - min_price) / min_price), 1) AS avg_spread_pct,
       ROUND(MAX(100.0 * (max_price - min_price) / min_price), 1) AS max_spread_pct,
       mode(cheapest_retailer)                                    AS usually_cheapest
FROM daily
GROUP BY ALL;
