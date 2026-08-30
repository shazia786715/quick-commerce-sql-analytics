-- =====================================================================
-- MODULE 2 · COHORT RETENTION & REPEAT PURCHASE
-- Business question(s):
--   1. What's the overall repeat purchase rate?
--   2. Put customers in cohorts by first-order month, track retention.
--   3. Are newer cohorts retaining better than older ones?
-- Tables: fact_orders, dim_customer
-- =====================================================================

-- Q1: What % of customers place more than one order (repeat rate)?
SELECT 
    COUNT(DISTINCT customer_id) AS total_customers,
    SUM(CASE WHEN order_count > 1 THEN 1 ELSE 0 END) AS repeat_customers,
    ROUND(100.0 * SUM(CASE WHEN order_count > 1 THEN 1 ELSE 0 END) / COUNT(*), 2) AS repeat_pct
FROM (
    SELECT customer_id, COUNT(*) AS order_count
    FROM fact_orders
    GROUP BY customer_id
) t;
-- ANSWER: 85.19% of customers (4,942 out of 5,801) place more than one order — a strong repeat rate.


-- Q2: Put every customer in a cohort by first-order month — how many new customers per cohort?
SELECT cohort_month, COUNT(*) AS new_customers
FROM (
    SELECT customer_id, DATE_FORMAT(MIN(order_ts), '%Y-%m') AS cohort_month
    FROM fact_orders
    GROUP BY customer_id
) t
GROUP BY cohort_month
ORDER BY cohort_month;
-- ANSWER: 18 monthly cohorts (Jan 2024 - Jun 2025), growing from 29 customers 
-- in the first month to 478 by the last month — steady customer base growth.


-- Q3: Cohort retention triangle — how many customers return in month 1, 2, 3?
WITH first_orders AS (
    SELECT customer_id, MIN(order_ts) AS first_order_date
    FROM fact_orders
    GROUP BY customer_id
),
orders_with_cohort AS (
    SELECT 
        o.customer_id,
        DATE_FORMAT(f.first_order_date, '%Y-%m') AS cohort_month,
        TIMESTAMPDIFF(MONTH, f.first_order_date, o.order_ts) AS month_number
    FROM fact_orders o
    JOIN first_orders f ON f.customer_id = o.customer_id
)
SELECT 
    cohort_month,
    COUNT(DISTINCT CASE WHEN month_number = 0 THEN customer_id END) AS month_0,
    COUNT(DISTINCT CASE WHEN month_number = 1 THEN customer_id END) AS month_1,
    COUNT(DISTINCT CASE WHEN month_number = 2 THEN customer_id END) AS month_2,
    COUNT(DISTINCT CASE WHEN month_number = 3 THEN customer_id END) AS month_3
FROM orders_with_cohort
GROUP BY cohort_month
ORDER BY cohort_month;
-- ANSWER: Counts distinct returning customers per relative month (same basis as Q4).
-- Month-1 retention lands at ~44-52% per cohort, then tapers gradually across 
-- months 2-3 — a healthy, gradual decline rather than a sharp drop-off.

-- Q4: Are newer cohorts retaining better than older ones?
SELECT 
    DATE_FORMAT(f.first_order_date, '%Y-%m') AS cohort_month,
    COUNT(DISTINCT o.customer_id) AS cohort_size,
    ROUND(100.0 * COUNT(DISTINCT CASE WHEN TIMESTAMPDIFF(MONTH, f.first_order_date, o.order_ts) = 1 THEN o.customer_id END) / COUNT(DISTINCT o.customer_id), 1) AS month1_retention_pct
FROM fact_orders o
JOIN (SELECT customer_id, MIN(order_ts) AS first_order_date FROM fact_orders GROUP BY customer_id) f 
    ON f.customer_id = o.customer_id
GROUP BY cohort_month
ORDER BY cohort_month;
-- ANSWER: Month-1 retention hovers around 44-52% across almost all cohorts, with 
-- no major decline over time — e.g. Jan 2024 (44.8%) vs Dec 2024 (51.3%). 
-- Retention is stable to slightly improving, not deteriorating, as the business scales.
-- (Note: 2025-05 and 2025-06 show lower/zero numbers because they're the most recent 
-- cohorts — not enough time has passed to observe their month-1 behavior yet.)
