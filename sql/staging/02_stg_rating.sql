-- Clean daily ratings.
--
-- Decision: CUMULATIVE_STAR_RATING = -1 on 30 rows. Each is a one-day blip that
-- returns to the normal value the next day, so -1 is a "not captured" code,
-- not a real rating. Set to NULL so it can't drag averages down or show as a
-- false drop in trend charts. Review counts on those days are unaffected.

CREATE OR REPLACE VIEW stg_rating AS
SELECT
    r.DIM_DATE_KEY,
    d.DT_DATE                                         AS dt,
    r.DIM_ACCOUNT_PRODUCT_KEY,
    p.ACCOUNT_PRODUCT_NAME                            AS product,
    p.BRAND_NAME                                      AS brand,
    p.RETAILER_NAME                                   AS retailer,
    p.CATEGORY_NAME                                   AS category,
    CASE WHEN r.CUMULATIVE_STAR_RATING BETWEEN 1 AND 5
         THEN r.CUMULATIVE_STAR_RATING END            AS star_rating,
    r.CUMULATIVE_REVIEWS                              AS cumulative_reviews,
    r.CUMULATIVE_RATINGS                              AS cumulative_ratings
FROM DIM_PRODUCT_RATING r
JOIN DIM_DATE  d USING (DIM_DATE_KEY)
JOIN v_product p USING (DIM_ACCOUNT_PRODUCT_KEY);
