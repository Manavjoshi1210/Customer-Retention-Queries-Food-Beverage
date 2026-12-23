-- ============================================================================
-- Project  : Customer Retention Queries — Food & Beverage (Part 2)
-- File     : 06_repeat_purchase_analysis.sql
-- Purpose  : Identify repeat buyers (2+ completed orders), compute repeat
--            purchase rates, inter-order gaps (via LAG), and compare behaviour
--            across regions and customer types.
-- Dialect  : SQLite 3.45+
-- ============================================================================

-- QUERY_ID: repeat_01_overall_summary
-- TITLE: Overall Repeat Purchase Summary (Network Baseline)
WITH order_gaps AS (
    SELECT
        o.customer_id,
        o.order_id,
        o.order_date,
        o.net_amount,
        julianday(o.order_date) - julianday(
            LAG(o.order_date) OVER (PARTITION BY o.customer_id ORDER BY o.order_date, o.order_id)
        ) AS days_since_prev_order
    FROM Orders o
    WHERE o.order_status = 'Completed'
),
customer_summary AS (
    SELECT
        customer_id,
        COUNT(order_id) AS completed_orders,
        SUM(net_amount) AS lifetime_net_revenue,
        AVG(net_amount) AS avg_order_value,
        AVG(days_since_prev_order) AS avg_gap_days
    FROM order_gaps
    GROUP BY customer_id
)
SELECT
    COUNT(*) AS purchasing_customers,
    SUM(CASE WHEN completed_orders = 1 THEN 1 ELSE 0 END) AS one_time_customers,
    SUM(CASE WHEN completed_orders >= 2 THEN 1 ELSE 0 END) AS repeat_customers,
    ROUND(100.0 * SUM(CASE WHEN completed_orders >= 2 THEN 1 ELSE 0 END) / COUNT(*), 2) AS repeat_purchase_rate_pct,
    ROUND(AVG(completed_orders), 2) AS avg_orders_per_buyer,
    ROUND(SUM(CASE WHEN completed_orders >= 2 THEN lifetime_net_revenue ELSE 0 END), 2) AS repeat_customer_revenue,
    ROUND(SUM(lifetime_net_revenue), 2) AS total_completed_revenue,
    ROUND(
        100.0 * SUM(CASE WHEN completed_orders >= 2 THEN lifetime_net_revenue ELSE 0 END)
        / NULLIF(SUM(lifetime_net_revenue), 0),
        2
    ) AS repeat_revenue_share_pct,
    ROUND(AVG(avg_gap_days), 1) AS avg_days_between_orders
FROM customer_summary;

-- QUERY_ID: repeat_02_by_region
-- TITLE: Repeat Purchase Rate & Behaviour Segmented by Region
WITH order_gaps AS (
    SELECT
        o.customer_id,
        o.order_id,
        o.order_date,
        o.net_amount,
        julianday(o.order_date) - julianday(
            LAG(o.order_date) OVER (PARTITION BY o.customer_id ORDER BY o.order_date, o.order_id)
        ) AS days_since_prev_order
    FROM Orders o
    WHERE o.order_status = 'Completed'
),
customer_summary AS (
    SELECT
        c.customer_id,
        c.region_id,
        COUNT(og.order_id) AS completed_orders,
        SUM(og.net_amount) AS lifetime_net_revenue,
        AVG(og.days_since_prev_order) AS avg_gap_days
    FROM order_gaps og
    JOIN Customers c ON og.customer_id = c.customer_id
    GROUP BY c.customer_id, c.region_id
)
SELECT
    rg.region_name,
    COUNT(*) AS purchasing_customers,
    SUM(CASE WHEN cs.completed_orders >= 2 THEN 1 ELSE 0 END) AS repeat_customers,
    ROUND(100.0 * SUM(CASE WHEN cs.completed_orders >= 2 THEN 1 ELSE 0 END) / COUNT(*), 2) AS repeat_rate_pct,
    ROUND(AVG(cs.completed_orders), 2) AS avg_orders_per_buyer,
    ROUND(AVG(cs.avg_gap_days), 1) AS avg_days_between_orders,
    ROUND(SUM(cs.lifetime_net_revenue) / SUM(cs.completed_orders), 2) AS avg_order_value,
    ROUND(AVG(cs.lifetime_net_revenue), 2) AS avg_revenue_per_buyer,
    ROUND(
        100.0 * SUM(CASE WHEN cs.completed_orders >= 2 THEN cs.lifetime_net_revenue ELSE 0 END)
        / NULLIF(SUM(cs.lifetime_net_revenue), 0),
        2
    ) AS repeat_revenue_share_pct,
    RANK() OVER (
        ORDER BY 1.0 * SUM(CASE WHEN cs.completed_orders >= 2 THEN 1 ELSE 0 END) / COUNT(*) DESC
    ) AS repeat_rate_rank
FROM customer_summary cs
JOIN Regions rg ON cs.region_id = rg.region_id
GROUP BY rg.region_id, rg.region_name
ORDER BY repeat_rate_pct DESC;

-- QUERY_ID: repeat_03_by_customer_type
-- TITLE: Repeat Purchase Rate & Behaviour Segmented by Customer Type
WITH order_gaps AS (
    SELECT
        o.customer_id,
        o.order_id,
        o.order_date,
        o.net_amount,
        julianday(o.order_date) - julianday(
            LAG(o.order_date) OVER (PARTITION BY o.customer_id ORDER BY o.order_date, o.order_id)
        ) AS days_since_prev_order
    FROM Orders o
    WHERE o.order_status = 'Completed'
),
customer_summary AS (
    SELECT
        c.customer_id,
        c.customer_type,
        COUNT(og.order_id) AS completed_orders,
        SUM(og.net_amount) AS lifetime_net_revenue,
        AVG(og.days_since_prev_order) AS avg_gap_days
    FROM order_gaps og
    JOIN Customers c ON og.customer_id = c.customer_id
    GROUP BY c.customer_id, c.customer_type
)
SELECT
    customer_type,
    COUNT(*) AS purchasing_customers,
    SUM(CASE WHEN completed_orders >= 2 THEN 1 ELSE 0 END) AS repeat_customers,
    ROUND(100.0 * SUM(CASE WHEN completed_orders >= 2 THEN 1 ELSE 0 END) / COUNT(*), 2) AS repeat_rate_pct,
    ROUND(AVG(completed_orders), 2) AS avg_orders_per_buyer,
    ROUND(AVG(avg_gap_days), 1) AS avg_days_between_orders,
    ROUND(SUM(lifetime_net_revenue) / SUM(completed_orders), 2) AS avg_order_value,
    ROUND(AVG(lifetime_net_revenue), 2) AS avg_revenue_per_buyer,
    ROUND(
        100.0 * SUM(CASE WHEN completed_orders >= 2 THEN lifetime_net_revenue ELSE 0 END)
        / NULLIF(SUM(lifetime_net_revenue), 0),
        2
    ) AS repeat_revenue_share_pct
FROM customer_summary
GROUP BY customer_type
ORDER BY repeat_rate_pct DESC;

-- QUERY_ID: repeat_04_by_region_and_type
-- TITLE: Repeat Purchase Rate Cross-Segmented by Region and Customer Type
WITH order_gaps AS (
    SELECT
        o.customer_id,
        o.order_id,
        o.order_date,
        o.net_amount,
        julianday(o.order_date) - julianday(
            LAG(o.order_date) OVER (PARTITION BY o.customer_id ORDER BY o.order_date, o.order_id)
        ) AS days_since_prev_order
    FROM Orders o
    WHERE o.order_status = 'Completed'
),
customer_summary AS (
    SELECT
        c.customer_id,
        c.region_id,
        c.customer_type,
        COUNT(og.order_id) AS completed_orders,
        SUM(og.net_amount) AS lifetime_net_revenue,
        AVG(og.days_since_prev_order) AS avg_gap_days
    FROM order_gaps og
    JOIN Customers c ON og.customer_id = c.customer_id
    GROUP BY c.customer_id, c.region_id, c.customer_type
)
SELECT
    rg.region_name,
    cs.customer_type,
    COUNT(*) AS purchasing_customers,
    SUM(CASE WHEN cs.completed_orders >= 2 THEN 1 ELSE 0 END) AS repeat_customers,
    ROUND(100.0 * SUM(CASE WHEN cs.completed_orders >= 2 THEN 1 ELSE 0 END) / COUNT(*), 2) AS repeat_rate_pct,
    ROUND(AVG(cs.completed_orders), 2) AS avg_orders_per_buyer,
    ROUND(AVG(cs.avg_gap_days), 1) AS avg_days_between_orders,
    ROUND(SUM(cs.lifetime_net_revenue) / SUM(cs.completed_orders), 2) AS avg_order_value,
    ROUND(AVG(cs.lifetime_net_revenue), 2) AS avg_ltv,
    RANK() OVER (
        ORDER BY 1.0 * SUM(CASE WHEN cs.completed_orders >= 2 THEN 1 ELSE 0 END) / COUNT(*) DESC
    ) AS repeat_rank
FROM customer_summary cs
JOIN Regions rg ON cs.region_id = rg.region_id
GROUP BY rg.region_name, cs.customer_type
ORDER BY repeat_rate_pct DESC, rg.region_name, cs.customer_type;

-- QUERY_ID: repeat_05_frequency_by_type
-- TITLE: Order Frequency Distribution by Customer Type
WITH customer_counts AS (
    SELECT
        c.customer_id,
        c.customer_type,
        COUNT(o.order_id) AS completed_orders
    FROM Customers c
    JOIN Orders o ON c.customer_id = o.customer_id AND o.order_status = 'Completed'
    GROUP BY c.customer_id, c.customer_type
),
bucketed AS (
    SELECT
        customer_type,
        CASE
            WHEN completed_orders = 1 THEN '1 Order (One-time)'
            WHEN completed_orders = 2 THEN '2 Orders'
            WHEN completed_orders BETWEEN 3 AND 4 THEN '3-4 Orders'
            WHEN completed_orders BETWEEN 5 AND 9 THEN '5-9 Orders'
            ELSE '10+ Orders (Power Buyer)'
        END AS freq_bucket,
        CASE
            WHEN completed_orders = 1 THEN 1
            WHEN completed_orders = 2 THEN 2
            WHEN completed_orders BETWEEN 3 AND 4 THEN 3
            WHEN completed_orders BETWEEN 5 AND 9 THEN 4
            ELSE 5
        END AS sort_order
    FROM customer_counts
)
SELECT
    freq_bucket,
    SUM(CASE WHEN customer_type = 'Individual' THEN 1 ELSE 0 END) AS individual,
    SUM(CASE WHEN customer_type = 'Corporate' THEN 1 ELSE 0 END) AS corporate,
    SUM(CASE WHEN customer_type = 'Subscription' THEN 1 ELSE 0 END) AS subscription,
    COUNT(*) AS total_buyers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_buyers
FROM bucketed
GROUP BY freq_bucket, sort_order
ORDER BY sort_order;

-- QUERY_ID: repeat_06_repeat_customers_list
-- TITLE: Repeat Customers Roster (2+ Completed Orders, Ranked by Net Revenue)
WITH order_gaps AS (
    SELECT
        o.customer_id,
        o.order_id,
        o.order_date,
        o.net_amount,
        julianday(o.order_date) - julianday(
            LAG(o.order_date) OVER (PARTITION BY o.customer_id ORDER BY o.order_date, o.order_id)
        ) AS days_since_prev_order
    FROM Orders o
    WHERE o.order_status = 'Completed'
),
repeat_roster AS (
    SELECT
        c.customer_id,
        c.full_name,
        rg.region_name,
        c.customer_type,
        MIN(og.order_date) AS first_order_date,
        MAX(og.order_date) AS last_order_date,
        COUNT(og.order_id) AS completed_orders,
        ROUND(AVG(og.days_since_prev_order), 1) AS avg_days_between_orders,
        ROUND(SUM(og.net_amount), 2) AS total_net_revenue,
        ROUND(AVG(og.net_amount), 2) AS avg_order_value
    FROM order_gaps og
    JOIN Customers c ON og.customer_id = c.customer_id
    JOIN Regions rg ON c.region_id = rg.region_id
    GROUP BY c.customer_id, c.full_name, rg.region_name, c.customer_type
    HAVING COUNT(og.order_id) >= 2
)
SELECT
    ROW_NUMBER() OVER (ORDER BY total_net_revenue DESC, completed_orders DESC) AS revenue_rank,
    customer_id,
    full_name,
    region_name,
    customer_type,
    first_order_date,
    last_order_date,
    completed_orders,
    avg_days_between_orders,
    avg_order_value,
    total_net_revenue
FROM repeat_roster
ORDER BY revenue_rank;
