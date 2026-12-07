-- Q3. How does Brightwell compare with PureHome and Sparkle & Co on
--     availability, price and ratings?

-- Head to head on matched products (same pack size)
CREATE OR REPLACE TABLE q3_head_to_head AS
SELECT s.segment, h.brand,
       ROUND(100.0 * COUNT(*) FILTER (WHERE h.is_oos) / COUNT(*), 1)     AS oos_pct,
       ROUND(AVG(h.regular_price), 2)                                     AS avg_regular_price,
       ROUND(AVG(h.effective_price), 2)                                   AS avg_paid_price,
       ROUND(100.0 * COUNT(*) FILTER (WHERE h.promotion_price IS NOT NULL)
             / COUNT(*) FILTER (WHERE NOT h.is_oos), 1)                   AS promo_day_pct
FROM stg_history h
JOIN stg_segments s USING (product)
GROUP BY ALL;

-- Price index: competitor price / Brightwell price, same product type,
-- same retailer, same day. Below 100 = competitor is cheaper.
CREATE OR REPLACE TABLE q3_price_index AS
WITH x AS (
    SELECT s.segment, h.retailer, h.dt, h.brand, h.effective_price
    FROM stg_history h
    JOIN stg_segments s USING (product)
    WHERE h.effective_price IS NOT NULL
)
SELECT c.segment, c.brand AS competitor,
       ROUND(100.0 * AVG(c.effective_price / b.effective_price), 1) AS price_index_vs_brightwell,
       COUNT(*)                                                     AS days_compared
FROM x c
JOIN x b
  ON b.segment = c.segment AND b.retailer = c.retailer AND b.dt = c.dt
 AND b.brand = 'Brightwell'
WHERE c.brand <> 'Brightwell'
GROUP BY ALL;

-- Ratings: start vs end of period per listing, then averaged by brand
CREATE OR REPLACE TABLE q3_ratings AS
WITH per_listing AS (
    SELECT DIM_ACCOUNT_PRODUCT_KEY, brand, product, retailer,
           arg_min(star_rating, dt) FILTER (WHERE star_rating IS NOT NULL) AS rating_start,
           arg_max(star_rating, dt) FILTER (WHERE star_rating IS NOT NULL) AS rating_end,
           MAX(cumulative_reviews) - MIN(cumulative_reviews)              AS reviews_gained
    FROM stg_rating
    GROUP BY ALL
)
SELECT brand,
       ROUND(AVG(rating_start), 2)                 AS avg_rating_start,
       ROUND(AVG(rating_end), 2)                   AS avg_rating_end,
       ROUND(AVG(rating_end - rating_start), 3)    AS avg_change,
       SUM(reviews_gained)                         AS reviews_gained
FROM per_listing
GROUP BY ALL;

-- Same, per Brightwell product (to find any product dragging the brand down)
CREATE OR REPLACE TABLE q3_ratings_by_product AS
SELECT brand, product,
       ROUND(AVG(start_r), 2) AS rating_start,
       ROUND(AVG(end_r), 2)   AS rating_end,
       ROUND(AVG(end_r - start_r), 3) AS change
FROM (
    SELECT brand, product, DIM_ACCOUNT_PRODUCT_KEY,
           arg_min(star_rating, dt) FILTER (WHERE star_rating IS NOT NULL) AS start_r,
           arg_max(star_rating, dt) FILTER (WHERE star_rating IS NOT NULL) AS end_r
    FROM stg_rating
    GROUP BY ALL
)
GROUP BY ALL;

-- New reviews in the period: stars by brand and month
CREATE OR REPLACE TABLE q3_reviews_monthly AS
SELECT brand,
       CAST(date_trunc('month', review_date) AS DATE)          AS month,
       COUNT(*)                                                 AS reviews,
       ROUND(AVG(stars), 2)                                     AS avg_stars,
       ROUND(100.0 * COUNT(*) FILTER (WHERE stars <= 2) / COUNT(stars), 1) AS pct_negative
FROM stg_reviews
GROUP BY ALL;

-- What negative reviews (1-2 stars) talk about: simple keyword themes
CREATE OR REPLACE TABLE q3_negative_themes AS
SELECT brand, product,
       CAST(date_trunc('month', review_date) AS DATE) AS month,
       CASE
           WHEN regexp_matches(lower(summary || ' ' || review_text), 'leak|seal|pump|packaging') THEN 'Leaking / packaging'
           WHEN regexp_matches(lower(summary || ' ' || review_text), 'price|money|expensive|value') THEN 'Price / value'
           WHEN regexp_matches(lower(summary || ' ' || review_text), 'smell|scent|fragrance')     THEN 'Smell'
           WHEN regexp_matches(lower(summary || ' ' || review_text), 'work|effective|clean|use quite a lot') THEN 'Performance'
           ELSE 'Other'
       END AS theme,
       COUNT(*) AS reviews
FROM stg_reviews
WHERE stars <= 2
GROUP BY ALL;
