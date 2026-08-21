-- Q1: Funnel — how many orders survive each stage?
SELECT event_type, COUNT(*) AS events
FROM fact_order_event
GROUP BY event_type
ORDER BY events DESC;
-- ANSWER: 26,504 orders placed → 24,413 delivered (92.1%). 
-- Biggest drop: Placed→Accepted (886 orders, 3.3%). 
-- Once accepted, 96%+ orders reach delivery.

-- Q2: Delivery-time stats (avg, min, max)?
SELECT 
    AVG(TIMESTAMPDIFF(MINUTE, p.event_ts, d.event_ts)) AS avg_minutes,
    MIN(TIMESTAMPDIFF(MINUTE, p.event_ts, d.event_ts)) AS min_minutes,
    MAX(TIMESTAMPDIFF(MINUTE, p.event_ts, d.event_ts)) AS max_minutes,
    COUNT(*) AS total_delivered
FROM fact_order_event p
JOIN fact_order_event d
    ON p.order_id = d.order_id
    AND p.event_type = 'Placed'
    AND d.event_type = 'Delivered';
-- ANSWER: Average delivery = 11.1 min (matches target). 
-- Fastest = 4 min, slowest = 41 min — the 41-min case is a clear SLA breach.

-- Q3: What % of delivered orders breach the 15-minute SLA?
SELECT 
    COUNT(*) AS total_orders,
    SUM(CASE WHEN TIMESTAMPDIFF(MINUTE, p.event_ts, d.event_ts) > 15 THEN 1 ELSE 0 END) AS breached,
    ROUND(100.0 * SUM(CASE WHEN TIMESTAMPDIFF(MINUTE, p.event_ts, d.event_ts) > 15 THEN 1 ELSE 0 END) / COUNT(*), 2) AS breach_pct
FROM fact_order_event p
JOIN fact_order_event d
    ON p.order_id = d.order_id
    AND p.event_type = 'Placed'
    AND d.event_type = 'Delivered';
-- ANSWER: 8.5% of delivered orders (2,076 out of 24,413) breach the 15-min SLA.
-- Roughly 1 in 12 orders takes longer than promised.


-- Q4: Which dark stores have the worst SLA breach rate?
SELECT 
    s.store_name,
    COUNT(*) AS total_orders,
    SUM(CASE WHEN TIMESTAMPDIFF(MINUTE, p.event_ts, d.event_ts) > 15 THEN 1 ELSE 0 END) AS breached,
    ROUND(100.0 * SUM(CASE WHEN TIMESTAMPDIFF(MINUTE, p.event_ts, d.event_ts) > 15 THEN 1 ELSE 0 END) / COUNT(*), 2) AS breach_pct
FROM fact_orders o
JOIN dim_dark_store s ON s.store_id = o.store_id
JOIN fact_order_event p ON p.order_id = o.order_id AND p.event_type = 'Placed'
JOIN fact_order_event d ON d.order_id = o.order_id AND d.event_type = 'Delivered'
GROUP BY s.store_name
ORDER BY breach_pct DESC
LIMIT 3;
-- ANSWER: Worst 3 stores: Nagpur DS-1 (23.3%), Nagpur DS-2 (19.7%), Kochi DS-1 (14.9%).
-- Nagpur city clearly has an operational problem — nearly 1 in 4 orders breach SLA there.


-- Q5: Does delivery slow down during peak hours (breakfast/lunch/dinner)?
SELECT 
    CASE 
        WHEN HOUR(p.event_ts) BETWEEN 7 AND 10 THEN 'Breakfast (7-10)'
        WHEN HOUR(p.event_ts) BETWEEN 12 AND 14 THEN 'Lunch (12-14)'
        WHEN HOUR(p.event_ts) BETWEEN 19 AND 21 THEN 'Dinner (19-21)'
        ELSE 'Off-Peak'
    END AS time_bucket,
    COUNT(*) AS orders,
    ROUND(AVG(TIMESTAMPDIFF(MINUTE, p.event_ts, d.event_ts)), 1) AS avg_delivery_min
FROM fact_order_event p
JOIN fact_order_event d ON p.order_id = d.order_id AND p.event_type = 'Placed' AND d.event_type = 'Delivered'
GROUP BY time_bucket
ORDER BY avg_delivery_min DESC;
-- ANSWER: Yes, mild slowdown in peak hours. Dinner is slowest (11.7 min), 
-- then Lunch (11.2), Breakfast (11.0) — all slower than Off-Peak (10.4 min).
-- Dinner sees the most congestion, likely due to highest simultaneous order volume.

-- Q6a: What's the overall cancellation rate?
SELECT 
    order_status,
    COUNT(*) AS orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct
FROM fact_orders
GROUP BY order_status;
-- ANSWER: 7.89% of orders (2,091 out of 26,504) are cancelled overall.

-- Q6b: What are the cancellation reasons?
SELECT return_reason, COUNT(*) AS orders
FROM fact_orders
WHERE order_status = 'Cancelled'
GROUP BY return_reason
ORDER BY orders DESC;
-- ANSWER: return_reason is not tracked for cancellations (only for post-delivery 
-- returns), so cancellation reason isn't available in this data — noting as a gap.
