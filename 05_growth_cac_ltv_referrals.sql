-- =====================================================================
-- MODULE 5 · GROWTH: CAC, LTV & REFERRAL CHAINS
-- Business question(s):
--   1. CAC by channel — which channel is cheapest?
--   2. LTV by channel and LTV:CAC ratio — which channels are efficient?
--   3. Referral chains — how deep do they go, what's the downstream value?
-- Tables: fact_marketing_spend, dim_customer, fact_orders
-- =====================================================================

-- Q1: CAC (Customer Acquisition Cost) by marketing channel
SELECT 
    m.channel,
    ROUND(SUM(m.spend_amount), 2) AS total_spend,
    SUM(m.new_customers_attributed) AS new_customers,
    ROUND(SUM(m.spend_amount) / NULLIF(SUM(m.new_customers_attributed), 0), 2) AS cac
FROM fact_marketing_spend m
GROUP BY m.channel
ORDER BY cac ASC;
-- ANSWER: Social Ads is the cheapest channel at ₹416.44 CAC, followed closely by 
-- Paid Search (₹423.99). Affiliate is the most expensive at ₹727.00 — nearly 
-- 1.75x costlier than Social Ads.

-- Q2: LTV (Lifetime Value) by acquisition channel
SELECT 
    c.acquisition_channel,
    COUNT(DISTINCT c.customer_id) AS customers,
    ROUND(SUM(o.final_amount) / COUNT(DISTINCT c.customer_id), 2) AS ltv
FROM dim_customer c
JOIN fact_orders o ON o.customer_id = c.customer_id AND o.order_status = 'Delivered'
GROUP BY c.acquisition_channel
ORDER BY ltv DESC;
-- ANSWER: LTV is fairly consistent across channels (₹7,277 - ₹7,765), with 
-- Paid Search highest and Influencer lowest. Unlike CAC, LTV doesn't vary 
-- dramatically by channel — the real differentiator will be the LTV:CAC ratio.

-- Q3: LTV:CAC Ratio — which channels are most efficient?
WITH cac_data AS (
    SELECT channel, 
           ROUND(SUM(spend_amount) / NULLIF(SUM(new_customers_attributed), 0), 2) AS cac
    FROM fact_marketing_spend
    GROUP BY channel
),
ltv_data AS (
    SELECT c.acquisition_channel AS channel,
           ROUND(SUM(o.final_amount) / COUNT(DISTINCT c.customer_id), 2) AS ltv
    FROM dim_customer c
    JOIN fact_orders o ON o.customer_id = c.customer_id AND o.order_status = 'Delivered'
    GROUP BY c.acquisition_channel
)
SELECT 
    l.channel,
    l.ltv,
    c.cac,
    ROUND(l.ltv / c.cac, 2) AS ltv_cac_ratio
FROM ltv_data l
LEFT JOIN cac_data c ON c.channel = l.channel
ORDER BY ltv_cac_ratio DESC;
-- ANSWER: Paid Search is the most efficient paid channel (18.31x LTV:CAC), 
-- closely followed by Social Ads (17.84x). Affiliate is the least efficient 
-- (10.40x) despite having a similar LTV to other channels — its high CAC drags 
-- down efficiency. Recommendation: shift budget toward Paid Search and Social 
-- Ads, away from Affiliate. Organic and Referral have no direct spend (hence no 
-- CAC), making them effectively "free" high-value acquisition sources.

-- Q4: Referral chain depth — how deep do referral trees go?
WITH RECURSIVE chain AS (
    SELECT customer_id, 0 AS depth
    FROM dim_customer 
    WHERE referrer_id IS NULL
    UNION ALL
    SELECT c.customer_id, ch.depth + 1
    FROM dim_customer c 
    JOIN chain ch ON c.referrer_id = ch.customer_id
)
SELECT 
    MAX(depth) AS max_referral_depth,
    SUM(CASE WHEN depth > 0 THEN 1 ELSE 0 END) AS referred_customers,
    COUNT(*) AS total_customers
FROM chain;
-- ANSWER: Referral chains go up to 5 levels deep, with 970 of 6,000 customers 
-- (16.2%) having been referred by someone else. This confirms the referral 
-- program creates genuine multi-level word-of-mouth growth, not just single-hop 
-- referrals.

