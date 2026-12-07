# Brightwell Home Care: weekly availability, pricing and competitor report

## How to run

```bash
pip install -r requirements.txt
# put the extract CSVs in data/
python build.py
```

`build.py` loads the CSVs into DuckDB, rebuilds the staging and mart SQL, and regenerates the report. Running it on next week's extract is the weekly refresh.

## Structure

| Path | What it does |
|---|---|
| `load.py` | Loads every CSV in `data/` into `brightwell.duckdb` |
| `db.py` | Helpers: `q()`, `describe()`, `run_sql_file()` |
| `sql/staging/` | Cleaning, one file per source table |
| `sql/marts/` | One model per business question |
| `report.py` | Builds the report from the marts |

## Approach

The SQL is layered the same way as a dbt project: raw tables are loaded as-is, staging views clean them and apply the decisions below, and mart tables answer each question. Because the report reads only from the marts, any update to a cleaning rule is picked up everywhere without further changes.
 
- **Q1 Availability:** out-of-stock rate over days recorded, by brand, retailer and week. Stock-outs are also grouped into episodes (consecutive days out of stock), since one long stock-out matters more than several single days. For each Brightwell stock-out, the matched competitor product at the same retailer on the same day shows what shoppers could buy instead.
- **Q2 Pricing:** each Brightwell listing-day is compared with MAP using the price the shopper paid. Breaches are split by cause: regular price, promotion, or loyalty price. Consistency is measured as the daily price spread across retailers for the same product.
- **Q3 Competitors:** each competitor product is matched to the Brightwell product of the same type and pack size. Prices are compared on the same retailer and day as an index (100 = same as Brightwell). Ratings are compared at the start and end of the period, and new reviews are tracked by month, with negative reviews grouped into themes by keyword.


## Data quality issues and how they were handled

Checked in order: structure first (keys, grain, gaps), then values.
 
| Check | Result | How it was handled |
|---|---|---|
| Primary keys unique and not null (all 10 tables) | Passed | - |
| Duplicates on the daily grain (listing + day) | None | - |
| Rows vs expected grain (120 listings x 122 days = 14,640) | 14,550: Sainsbury's missing for all 30 products, 22-24 Aug (90 rows), in both history and rating tables | Not filled in. All rates use days recorded, so Sainsbury's is based on 119 days. No stock-out episode touched the gap, so it doesn't affect the results. |
| Blank regular prices | 267, all on out-of-stock days | Expected behaviour (price hidden when unavailable). Price analysis uses in-stock days. |
| Zero/negative prices, promo price at or above regular, promo text without price | None | - |
| Price outliers (vs each listing's median) | None | - |
| Orphan keys across all joins | None | - |
| MAP filled only for Brightwell, same across retailers | Passed | - |
| Amazon-only columns filled only for Amazon | Passed | - |
| Daily star rating of -1 | 30 rows, each a one-day blip that returns to normal | Treated as "not captured" and set to NULL |
| Review star rating of -1 | 56 reviews | Set to NULL; review text kept for theme analysis |
| Cumulative review counts decreasing | None | - |
| `DUPLICATE_GROUP` | Unique on every row, so it doesn't group anything | Duplicates found by content instead (same listing, date, stars, title and text): 23 removed, 4,830 to 4,807 reviews |
 
In practice I'd raise the Sainsbury's gap and the -1 codes with the data collection team.


## Assumptions

- **Price paid** is the promotion price when one is running, otherwise the regular price.
- **Loyalty prices** (e.g. Clubcard) are reported separately from other MAP breaches, since whether they fall under MAP policy is Brightwell's call.
- **Matched products:** in Bathroom, Brightwell has two 500ml products; the Bathroom Mousse is treated as the like-for-like match. All other matches are the same product type and pack size.
- **Identical reviews** on the same listing and day are one review captured twice.
- **Missing days** are never treated as in stock or out of stock, so stock-out episodes break at a gap.
- **Usual price** is the median in-stock price for that listing over the period.
- There is no sales data, so impact is described through how often something happened, how long it lasted, and (for MAP) how far below MAP the price went, not revenue.


## Use of AI tools

I used Claude (Anthropic) throughout as a coding assistant. It helped me plan the approach and suggested the data quality checks. It also wrote the loading code, some of the staging and mart SQL, and the report code, based on the checks I ran and the decisions I made from the results of my EDA, and helped me choose which visuals fitted the report best. I ran every check and query, checked the outputs against the raw data, decided how to handle each data quality issue, questioned results that didn't look right, and wrote the findings and recommendations myself.
