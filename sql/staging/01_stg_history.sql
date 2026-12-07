-- Clean daily pricing and availability: one row per listing per recorded day.
--
-- Decisions (from the data quality checks):
--   * Sainsbury's 22-24 Aug is missing for all products. Rows don't exist,
--     so nothing to remove; they are never filled in or treated as out of stock.
--   * REGULAR_PRICE is blank only on out-of-stock days (retailer hides the price),
--     so it stays NULL and price analysis uses in-stock days only.
--   * effective_price = what the shopper pays: promotion price if one is running,
--     otherwise the regular price.

CREATE OR REPLACE VIEW stg_history AS
SELECT
    h.DIM_DATE_KEY,
    d.DT_DATE                                         AS dt,
    CAST(date_trunc('week', d.DT_DATE) AS DATE)       AS week_start,
    h.DIM_ACCOUNT_PRODUCT_KEY,
    p.ACCOUNT_PRODUCT_ID,
    p.ACCOUNT_PRODUCT_NAME                            AS product,
    p.BRAND_NAME                                      AS brand,
    p.RETAILER_NAME                                   AS retailer,
    p.CATEGORY_NAME                                   AS category,
    p.MAP_PRICE                                       AS map_price,
    h.REGULAR_PRICE                                   AS regular_price,
    h.PROMOTION_PRICE                                 AS promotion_price,
    h.PROMO_TYPE                                      AS promo_type,
    h.PROMOTION_TEXT                                  AS promotion_text,
    COALESCE(h.PROMOTION_PRICE, h.REGULAR_PRICE)      AS effective_price,
    h.AVAILABILITY = 'OUT OF STOCK'                   AS is_oos,
    h.FIRST_PARTY_WON_BUY_BOX                         AS first_party_won_buy_box,
    h.THIRD_PARTY_SELLER                              AS third_party_seller
FROM DIM_PRODUCT_HISTORY h
JOIN DIM_DATE  d USING (DIM_DATE_KEY)
JOIN v_product p USING (DIM_ACCOUNT_PRODUCT_KEY);
