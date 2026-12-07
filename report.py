"""
Builds report.html from the mart tables. Runs via build.py (or directly after a build).
"""

from datetime import date
from pathlib import Path

import duckdb
import plotly.express as px

ROOT = Path(__file__).parent
DB_PATH = ROOT / "brightwell.duckdb"
OUT = ROOT / "report.html"

# ---------------------------------------------------------------------------
# Findings - these will appear above each section.
# ---------------------------------------------------------------------------
FINDINGS = {
    "q1": """
        <p><b>Overall, Brightwell's availability is strong. Products were out of stock on about 1% of days or less at every retailer, compare to PureHome with 6% at it's highest. The problem period appeared to be the first half of August.</b></p>
        <p><b>Recommendation:</b> <ol> <li>Since the August stock shortages were concentrated in two high-volume products on Amazon, I'd check stock planning for those products with Aamazon before the next seasonal peak.</li> 
         <li>I'd also add an alert to this weekly report: any listin gout of stock for two or more days  in a row gets flagged. This gives the team time to act within days rather than the end of the month.</li> </ol></p>
    """,
    "q2": """
        <p><b>Amazon and Sainsbury's never went below MAP. Every breach was on laundry products and Tesco and Ocado, and the two have different causes. At Ocado, everyday shelf price sat below MAP from the end of June to the end of July, on about 15% 
        of Brightwell;s Ocado listing-days. At Tesco, it's a loyalty price drops below MAP in a repeating mid-week pattern which looks like a scheduled offer for members.</b> </p>
        <p><b>Recommendation:</b> Ocado is the the priority. It breaches against the regular price, so every shopper saw it, and it lasted a month. I would raise this with the Ocado account team. For Tesco, 
        Brightwell needs to decide whether the loyalty prices fall under its MAP policy. Similar to stock, I would add a MAP alert to the weekly report so breaches will also get caught earlier.</p>
    """,
    "q3": """
        <p><b>Both competitors are cheaper on matched products. PureHome by about 18% on average and Sparkle & Co by about 9%. The biggest gap is bathroom cleaner, where PureHome is around 26% cheaper. Brightwell is the premium option and until late 
        August the reviews justified that premium. In September, new review scores dropped below both competitors with many complaints about leaking packaging and some reviewers saying the packaging had recently changed.</b>  </p>
        <p><b>Recommendation:</b> The packaging issue is the priority as quite a few negative reviews complain about this. I would look to change the packaging supplier, and respond to the affected reviews. I would wait on considering price changes as the 
        recent negative reviews suggest more of an early warning.</p>
    """,
    "data_notes": """
        <ul>
          <li>Sainsbury's data missing 22-24 Aug for all products (90 rows). Not filled in; rates use days recorded.</li>
          <li>Blank prices occur only on out-of-stock days; price analysis uses in-stock days.</li>
          <li>Rating of -1 (30 daily rows, 56 reviews) treated as not captured and excluded.</li>
          <li>Identical reviews (same listing, date, stars and text) counted once.</li>
        </ul>
    """,
}

BRAND_COLOURS = {"Brightwell": "#1f6feb", "PureHome": "#9a6700", "Sparkle & Co": "#8250df"}


def df(con, sql):
    return con.execute(sql).df()


def fig_html(fig):
    fig.update_layout(template="plotly_white", margin=dict(l=40, r=20, t=50, b=40), height=400)
    return fig.to_html(full_html=False, include_plotlyjs=False)


def table_html(frame):
    return frame.to_html(index=False, classes="tbl", border=0, na_rep="-")


def main():
    # Reuse build.py's connection if it exists, otherwise open it'll be read-only.
    import db
    con = db._con if db._con is not None else duckdb.connect(str(DB_PATH), read_only=True)
    parts = []

    # ---------------- Q1 ----------------
    weekly = df(con, "SELECT * FROM q1_oos_weekly ORDER BY week_start")
    f1 = px.line(weekly, x="week_start", y="oos_pct", color="brand", markers=True,
                 color_discrete_map=BRAND_COLOURS,
                 title="Out-of-stock rate by week (% of listing-days)",
                 labels={"week_start": "Week starting", "oos_pct": "% out of stock"})

    by_ret = df(con, "SELECT * FROM q1_oos_by_retailer ORDER BY brand, retailer")
    f2 = px.bar(by_ret, x="retailer", y="oos_pct", color="brand", barmode="group",
                color_discrete_map=BRAND_COLOURS,
                title="Out-of-stock rate by retailer, June-September",
                labels={"oos_pct": "% out of stock", "retailer": ""})

    episodes = df(con, """
        SELECT product, retailer, started, ended, days_out, touches_data_gap
        FROM q1_oos_episodes WHERE brand = 'Brightwell'
        ORDER BY days_out DESC, started LIMIT 10""")
    alts = df(con, "SELECT * FROM q1_oos_alternatives ORDER BY brightwell_oos_days DESC, product")

    parts.append(f"""
      <h2>1. Availability</h2>{FINDINGS['q1']}
      {fig_html(f1)}{fig_html(f2)}
      <h3>Longest Brightwell stock-outs</h3>{table_html(episodes)}
      <h3>What shoppers saw instead (matched competitor, same retailer, same day)</h3>{table_html(alts)}
    """)

    # ---------------- Q2 ----------------
    # map_ret = df(con, "SELECT * FROM q2_map_by_retailer ORDER BY pct_below_map DESC")
    # print(map_ret)
    breaching = df(con, """
    SELECT d.dt, d.product || ' (' || d.retailer || ')' AS listing,
           d.effective_price AS "Price paid", d.map_price AS "MAP"
    FROM q2_map_daily d
    JOIN q2_map_by_listing l USING (product, retailer)
    ORDER BY d.dt""")
    # print(breaching['listing'].unique())
    long = breaching.melt(id_vars=["dt", "listing"], var_name="series", value_name="price")
    f3 = px.line(long, x="dt", y="price", color="series", line_dash="series",
                facet_col="listing", facet_col_wrap=2,
                title="Price paid vs MAP for listings that went below MAP",
                labels={"dt": "", "price": "£"})
    f3.update_yaxes(matches=None)

    map_weekly = df(con, "SELECT * FROM q2_map_weekly ORDER BY week_start")
    f4 = px.line(map_weekly, x="week_start", y="pct_below_map", color="retailer", markers=True,
                 title="Share of Brightwell listing-days below MAP, by week",
                 labels={"week_start": "Week starting", "pct_below_map": "% below MAP"})

    map_listing = df(con, "SELECT * FROM q2_map_by_listing ORDER BY days_below_map DESC LIMIT 10")
    spread = df(con, "SELECT * FROM q2_price_spread ORDER BY avg_spread_pct DESC")

    parts.append(f"""
      <h2>2. Pricing and MAP</h2>{FINDINGS['q2']}
      {fig_html(f4)}{fig_html(f3)}
      <h3>Listings most often below MAP</h3>{table_html(map_listing)}
      <h3>Price spread across retailers (same product, same day)</h3>{table_html(spread)}
    """)

    # ---------------- Q3 ----------------
    idx = df(con, "SELECT * FROM q3_price_index ORDER BY segment, competitor")
    # check = df(con,"SELECT COUNT(*) FROM stg_reviews")
    # print(check)
    f5 = px.bar(idx, x="segment", y="price_index_vs_brightwell", color="competitor", barmode="group",
                color_discrete_map=BRAND_COLOURS,
                title="Competitor price vs Brightwell (100 = same price, below 100 = cheaper)",
                labels={"price_index_vs_brightwell": "Price index", "segment": ""})
    f5.add_hline(y=100, line_dash="dash", line_color="grey")

    monthly = df(con, "SELECT * FROM q3_reviews_monthly ORDER BY month")
    f6 = px.line(monthly, x="month", y="avg_stars", color="brand", markers=True,
                 color_discrete_map=BRAND_COLOURS,
                 title="Average stars of new reviews, by month",
                 labels={"avg_stars": "Average stars", "month": ""})

    themes = df(con, """
        SELECT brand, theme, SUM(reviews) AS negative_reviews
        FROM q3_negative_themes GROUP BY ALL ORDER BY brand, negative_reviews DESC""")
    f7 = px.bar(themes, x="brand", y="negative_reviews", color="theme",
                title="What 1-2 star reviews are about",
                labels={"negative_reviews": "Negative reviews", "brand": ""})

    h2h = df(con, "SELECT * FROM q3_head_to_head ORDER BY segment, brand")
    ratings = df(con, "SELECT * FROM q3_ratings ORDER BY brand")

    parts.append(f"""
      <h2>3. Competitors</h2>{FINDINGS['q3']}
      {fig_html(f5)}{fig_html(f6)}{fig_html(f7)}
      <h3>Head to head on matched products</h3>{table_html(h2h)}
      <h3>Ratings, start vs end of period</h3>{table_html(ratings)}
    """)

    parts.append(f"<h2>Data notes</h2>{FINDINGS['data_notes']}")

    html = f"""<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8">
<title>Brightwell weekly report</title>
<script src="https://cdn.plot.ly/plotly-2.35.2.min.js"></script>
<style>
  body {{ font-family: -apple-system, Segoe UI, Roboto, sans-serif; max-width: 1000px;
         margin: 40px auto; padding: 0 20px; color: #1f2328; line-height: 1.5; }}
  h1 {{ margin-bottom: 0; }} h2 {{ margin-top: 48px; border-bottom: 1px solid #d0d7de; padding-bottom: 6px; }}
  .sub {{ color: #656d76; margin-top: 4px; }}
  .tbl {{ border-collapse: collapse; font-size: 13px; width: 100%; margin-bottom: 16px; }}
  .tbl th, .tbl td {{ padding: 6px 8px; border-bottom: 1px solid #eaeef2; text-align: left; }}
  .tbl th {{ background: #f6f8fa; }}
</style></head><body>
<h1>Brightwell Home Care: availability, pricing and competitors</h1>
<p class="sub">1 June to 30 September 2026 &middot; generated {date.today():%d %b %Y}</p>
{''.join(parts)}
</body></html>"""

    OUT.write_text(html, encoding="utf-8")
    print(f"  wrote {OUT}")


if __name__ == "__main__":
    main()
