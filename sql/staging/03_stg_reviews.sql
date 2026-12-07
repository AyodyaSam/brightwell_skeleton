-- Clean individual reviews, one row per real review.
--
-- Decisions:
--   * STAR_RATING = -1 on 56 reviews: same "not captured" code as ratings.
--     Set to NULL. The review text is still kept for theme analysis.
--   * DUPLICATE_GROUP is unique on every row, so it doesn't group anything.
--     Instead, reviews with the same listing, same date, same stars, same
--     title and same text are treated as one review captured twice.
--     Assumption: two different customers writing the identical review on the
--     same product on the same day is very unlikely.

CREATE OR REPLACE VIEW stg_reviews AS
SELECT
    pr.DIM_ACCOUNT_PRODUCT_KEY,
    rv.DIM_REVIEW_KEY,
    CAST(strptime(CAST(pr.START_DATE AS VARCHAR), '%Y%m%d') AS DATE) AS review_date,
    p.ACCOUNT_PRODUCT_NAME                            AS product,
    p.BRAND_NAME                                      AS brand,
    p.RETAILER_NAME                                   AS retailer,
    p.CATEGORY_NAME                                   AS category,
    CASE WHEN rv.STAR_RATING BETWEEN 1 AND 5
         THEN rv.STAR_RATING END                      AS stars,
    rv.SUMMARY                                        AS summary,
    rv.TEXT                                           AS review_text,
    rv.HAS_IMAGE                                      AS has_image
FROM DIM_PRODUCT_REVIEW pr
JOIN DIM_REVIEW rv USING (DIM_REVIEW_KEY)
JOIN v_product  p  USING (DIM_ACCOUNT_PRODUCT_KEY)
QUALIFY ROW_NUMBER() OVER (
    PARTITION BY pr.DIM_ACCOUNT_PRODUCT_KEY, pr.START_DATE,
                 rv.STAR_RATING, rv.SUMMARY, rv.TEXT
    ORDER BY rv.DIM_REVIEW_KEY
) = 1;
