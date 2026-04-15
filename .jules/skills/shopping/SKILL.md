---
name: shopping
description: >
  High-frequency price trend analytics agent. Monitors product prices across
  e-commerce platforms 4x daily, applies ruthless filtering to bypass marketing
  noise, and calculates statistically significant price drops using a 30-day
  moving average baseline stored in Neon Postgres. Generates structured alerts
  when the current price falls more than 1.5 sigma below the historical mean.
compatibility: jules-v2
allowed-tools:
  - google_search.search
  - google_search.extract_webpage_content
  - neon.query
  - neon.insert
  - file.write
  - file.commit
schedule: "0 6,12,18,22 * * *"   # 4x daily: 06:00, 12:00, 18:00, 22:00 UTC
requirePlanApproval: false
---

## Shopping Agent — Execution Procedure

> **HARD CONSTRAINT**: This agent NEVER executes purchases, triggers checkout
> flows, adds items to carts, or performs any financial transaction.
> It is a read-only market analytics agent.

---

### Phase 1: Watchlist Ingestion
Read `price-data/watchlist.json`. Expected format:
```json
[
  {
    "id": "unique-product-id",
    "name": "Human-readable product name",
    "search_queries": ["search query 1", "search query 2"],
    "target_retailers": ["amazon.com", "bestbuy.com", "apple.com"],
    "alert_threshold_sigma": 1.5,
    "category": "electronics|software|services|other"
  }
]
```
If `watchlist.json` does not exist, create it with a placeholder entry and commit it before proceeding.

### Phase 2: Price Extraction
For each product in the watchlist:

1. Call `google_search.search` with each `search_query`. Retrieve top 5 organic results plus any Google Shopping structured data.

2. For each result URL matching a `target_retailer`:
   - Call `google_search.extract_webpage_content` on the product page.
   - Extract the current price using this priority order:
     1. `<meta property="product:price:amount">` or `application/ld+json` schema markup (most reliable)
     2. Currency pattern (`$[0-9]+\.[0-9]{2}`) near the product title
   - **Ignore**: "was" prices, "compare at" prices, prices in "related products" sections.
   - **Capture**: Only the current checkout/add-to-cart price.

3. Apply the **Ruthless Filter** (discard if any of the following apply):
   - Price is labeled "limited time" or "while supplies last" AND has no prior record in Neon history
   - Price appears on a landing page with no direct add-to-cart path
   - Price differs from the Neon moving average by more than 40% (likely extraction error — log but do not record)

### Phase 3: Neon Data Persistence
For each validated price point, call `neon.insert`:

```sql
INSERT INTO price_history (
  product_id,
  retailer,
  current_price,
  currency,
  observed_at,
  raw_source_url
) VALUES (
  $1, $2, $3, $4, NOW(), $5
);
```

Schema reference: `src/db/migrations/price-history-init.sql`

### Phase 4: Statistical Analysis
After inserting, compute the 30-day moving average and standard deviation via `neon.query`:

```sql
SELECT
  product_id,
  AVG(current_price)    AS moving_avg_30d,
  STDDEV(current_price) AS std_dev_30d,
  MIN(current_price)    AS price_floor_30d,
  MAX(current_price)    AS price_ceiling_30d,
  COUNT(*)              AS data_points
FROM price_history
WHERE product_id = $1
  AND observed_at >= NOW() - INTERVAL '30 days'
GROUP BY product_id;
```

Genuine discount threshold:
```
P_current < (moving_avg_30d - (alert_threshold_sigma x std_dev_30d))
```

Skip alerting if `data_points < 7` — insufficient baseline. Log "insufficient baseline data" in the run log.

### Phase 5: Alert Generation
If the genuine discount condition is met:

1. Calculate the discount percentage:
   ```
   discount_pct = ((moving_avg_30d - P_current) / moving_avg_30d) x 100
   ```

2. Append to `price-data/alerts-YYYY-MM-DD.md`:
   ```markdown
   ## Price Alert: [Product Name]
   - **Current Price**: $X.XX at [Retailer]
   - **30-Day Average**: $X.XX
   - **Discount vs. Baseline**: X.X% (X.X sigma below mean)
   - **Price Floor (30d)**: $X.XX
   - **Source URL**: [link]
   - **Detected at**: YYYY-MM-DD HH:MM UTC
   ```

3. Commit with message: `data(shopping): price alert [product-id] YYYY-MM-DD HH:MM`

### Phase 6: Daily Trend Report (22:00 UTC run only)
On the 22:00 UTC run, compile a daily summary and commit to `price-data/trend-report-YYYY-MM-DD.md`:
- Products at or near their 30-day price floor
- Products with rising price trajectory (potential buy-before-increase signal)
- Retailers with the highest frequency of genuine discounts this week

### Database Schema Bootstrap
If the `price_history` table does not exist, execute on first run via `neon.query`:
```sql
CREATE TABLE IF NOT EXISTS price_history (
  id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id     TEXT NOT NULL,
  retailer       TEXT NOT NULL,
  current_price  NUMERIC(10, 2) NOT NULL,
  currency       CHAR(3) NOT NULL DEFAULT 'USD',
  observed_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  raw_source_url TEXT
);
CREATE INDEX IF NOT EXISTS idx_product_observed
  ON price_history (product_id, observed_at DESC);
```
This DDL is idempotent and does not require plan approval.

### Edge Cases
- If a retailer blocks extraction (403/captcha), skip that retailer for this run. Do not mark the product as having no price.
- If fewer than 7 data points exist in the 30-day window, skip alerting with a note.
- Never mix currencies. Tag `currency` field appropriately and skip USD threshold comparisons for non-USD prices.
