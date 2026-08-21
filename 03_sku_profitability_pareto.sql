-- =====================================================================
-- MODULE 3 · SKU PROFITABILITY & PARETO (ABC)
-- Business question(s):
--   1. What's the contribution profit per SKU (revenue - cost - fee)?
--   2. What % of profit do the top 20% of SKUs generate (80/20 rule)?
--   3. Which SKUs are loss-making (delist candidates)?
--   4. Profit by category and brand.
-- Tables: fact_order_item, dim_sku, fact_orders
-- =====================================================================

-- Q1: Top 10 most profitable SKUs
SELECT 
    i.sku_id,
    s.product_name,
    SUM(i.unit_price * i.quantity) AS revenue,
    SUM(i.unit_price * i.quantity - i.unit_cost * i.quantity - i.unit_price * i.quantity * s.marketplace_fee_pct / 100.0) AS profit
FROM fact_order_item i
JOIN dim_sku s ON s.sku_id = i.sku_id
JOIN fact_orders o ON o.order_id = i.order_id AND o.order_status = 'Delivered'
GROUP BY i.sku_id, s.product_name
ORDER BY profit DESC
LIMIT 10;
-- ANSWER: Top performer is Pampers Baby Cereal (₹4.42L profit), followed by 
-- Wecool USB Cable (₹3.58L) and Maggi Instant Noodles (₹3.39L). 
-- Top 10 SKUs are dominated by daily essentials and FMCG items.


-- Q2: Which SKUs are loss-making (delist candidates)?
SELECT 
    i.sku_id,
    s.product_name,
    SUM(i.unit_price * i.quantity - i.unit_cost * i.quantity - i.unit_price * i.quantity * s.marketplace_fee_pct / 100.0) AS profit
FROM fact_order_item i
JOIN dim_sku s ON s.sku_id = i.sku_id
JOIN fact_orders o ON o.order_id = i.order_id AND o.order_status = 'Delivered'
GROUP BY i.sku_id, s.product_name
HAVING profit < 0
ORDER BY profit ASC;
-- ANSWER: Exactly 15 SKUs are loss-making — matches expected planted loss-makers. 
-- Worst offender: Farm Apple 1kg (-₹2.17L loss), followed by Vim Dishwash 500ml 
-- (-₹0.82L) and Amul Bread (-₹0.39L). These 15 SKUs are clear delisting candidates 
-- unless pricing/cost structure is fixed.

-- Q3: 80/20 Pareto — what % of profit do the top 20% of SKUs generate?
WITH sku_profit AS (
    SELECT 
        i.sku_id,
        SUM(i.unit_price * i.quantity - i.unit_cost * i.quantity - i.unit_price * i.quantity * s.marketplace_fee_pct / 100.0) AS profit
    FROM fact_order_item i
    JOIN dim_sku s ON s.sku_id = i.sku_id
    JOIN fact_orders o ON o.order_id = i.order_id AND o.order_status = 'Delivered'
    GROUP BY i.sku_id
),
ranked AS (
    SELECT 
        sku_id, 
        profit,
        NTILE(5) OVER (ORDER BY profit DESC) AS quintile
    FROM sku_profit
    WHERE profit > 0
)
SELECT 
    quintile,
    COUNT(*) AS sku_count,
    ROUND(SUM(profit), 2) AS total_profit,
    ROUND(100.0 * SUM(profit) / SUM(SUM(profit)) OVER (), 2) AS pct_of_profit
FROM ranked
GROUP BY quintile
ORDER BY quintile;
-- ANSWER: Classic 80/20 pattern confirmed — the top 20% of profitable SKUs 
-- (30 SKUs) generate 67.98% of total profit, while the bottom 20% contribute 
-- just 0.31%. This validates focusing inventory/marketing investment on the 
-- top quintile of SKUs.

-- Q4: Profit by category
SELECT 
    s.category,
    ROUND(SUM(i.unit_price * i.quantity - i.unit_cost * i.quantity - i.unit_price * i.quantity * s.marketplace_fee_pct / 100.0), 2) AS total_profit
FROM fact_order_item i
JOIN dim_sku s ON s.sku_id = i.sku_id
JOIN fact_orders o ON o.order_id = i.order_id AND o.order_status = 'Delivered'
GROUP BY s.category
ORDER BY total_profit DESC;
-- ANSWER: Packaged Food is the most profitable category (₹14.44L), closely 
-- followed by Dairy & Bakery (₹13.72L) and Home & Kitchen (₹12.61L). 
-- Cold Drinks & Juices is the weakest category (₹4.02L) — worth reviewing 
-- pricing or promotion strategy there.
