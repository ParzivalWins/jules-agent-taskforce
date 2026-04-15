-- Migration: price-history-init
-- Created by: Jules Shopping Agent (bootstrap)
-- Purpose: Initial schema for price trend analytics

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

CREATE INDEX IF NOT EXISTS idx_retailer
  ON price_history (retailer);

COMMENT ON TABLE price_history IS
  'Price observations collected by the Jules Shopping Agent. '
  'One row per product-retailer-observation. Used for 30-day moving average and sigma-threshold alerting.';
