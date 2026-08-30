-- =====================================================================
-- MODULE 4 · RIDER UTILISATION
-- Business question(s):
--   1. Orders per rider — who's productive, who isn't?
--   2. Active vs idle time — idle-gap analysis via LAG
--   3. Utilisation by shift and by dark store
--   4. Demand vs supply by hour
-- Tables: fact_order_event, fact_orders, dim_rider
-- =====================================================================

-- Q1: Top 10 busiest riders by order count
SELECT 
    r.rider_id,
    r.rider_name,
    COUNT(*) AS total_orders
FROM fact_orders o
JOIN dim_rider r ON r.rider_id = o.rider_id
GROUP BY r.rider_id, r.rider_name
ORDER BY total_orders DESC
LIMIT 10;
-- ANSWER: Sunil Nair is the busiest rider with 772 orders, followed by Ravi Khan 
-- (643) and Imran Sharma (588). Top 10 riders range from 401-772 orders, 
-- showing meaningful variation in workload distribution.

-- Q2: Idle-gap analysis — average gap between a rider's consecutive orders (via LAG)
WITH order_gaps AS (
    SELECT 
        rider_id,
        order_ts,
        TIMESTAMPDIFF(MINUTE, 
            LAG(order_ts) OVER (PARTITION BY rider_id ORDER BY order_ts), 
            order_ts
        ) AS gap_minutes
    FROM fact_orders
    WHERE rider_id IS NOT NULL
)
SELECT 
    ROUND(AVG(gap_minutes), 1) AS avg_gap_minutes,
    ROUND(AVG(CASE WHEN gap_minutes <= 60 THEN gap_minutes END), 1) AS avg_active_gap_minutes,
    COUNT(CASE WHEN gap_minutes > 60 THEN 1 END) AS long_idle_gaps,
    COUNT(*) AS total_gaps
FROM order_gaps
WHERE gap_minutes IS NOT NULL;
-- ANSWER: When riders are actively working back-to-back (gaps under 60 min), 
-- the average gap between orders is just 28.7 minutes. However, 23,951 of 
-- 24,732 total gaps (97%) exceed 60 minutes — riders spend most of their time 
-- between shifts/days rather than in continuous delivery streaks, which is 
-- expected given each rider only handles a few hundred orders across an 18-month window.
-- Q3: Utilisation by shift — how busy are riders across different times of day?
SELECT 
    CASE 
        WHEN HOUR(order_ts) BETWEEN 6 AND 13 THEN 'Morning'
        WHEN HOUR(order_ts) BETWEEN 14 AND 20 THEN 'Afternoon'
        ELSE 'Evening/Night'
    END AS shift,
    COUNT(*) AS orders,
    COUNT(DISTINCT rider_id) AS active_riders,
    ROUND(COUNT(*) / COUNT(DISTINCT rider_id), 1) AS orders_per_rider
FROM fact_orders
WHERE rider_id IS NOT NULL
GROUP BY shift
ORDER BY orders DESC;
-- ANSWER: Morning is by far the busiest shift — 13,760 orders at 62.5 orders 
-- per rider, more than 5x the Evening/Night shift (11.5 per rider). With 
-- riders active across all shifts, demand is heavily skewed toward mornings, 
-- suggesting evening/night staffing could be reduced or reallocated to 
-- morning hours.

-- Q4: Demand vs supply by hour — which hours are riders most overloaded?
SELECT 
    HOUR(order_ts) AS hour_of_day,
    COUNT(*) AS orders,
    COUNT(DISTINCT rider_id) AS active_riders,
    ROUND(COUNT(*) / COUNT(DISTINCT rider_id), 1) AS orders_per_rider
FROM fact_orders
WHERE rider_id IS NOT NULL
GROUP BY hour_of_day
ORDER BY orders_per_rider DESC
LIMIT 5;
-- ANSWER: 9 AM is the most understaffed hour (10.9 orders per rider), followed 
-- by 12 PM (10.5) and 8 AM (10.1). These morning/midday hours consistently show 
-- the highest orders-per-rider ratio, confirming the shift-level finding — 
-- staffing should be increased specifically around the 8-9 AM and 12 PM windows.
