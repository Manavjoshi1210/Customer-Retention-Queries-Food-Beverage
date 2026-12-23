-- ============================================================================
-- Project  : Customer Retention Queries — Food & Beverage (Part 2)
-- File     : 05_churn_analysis.sql
-- Purpose  : 90-day inactivity churn identification, churn rate calculation,
--            and segmentation by region and customer type.
-- Dialect  : SQLite 3.45+
-- Rules    : - Qualifying orders: order_status = 'Completed'
--            - Reference date (as_of_date): latest completed order date in DB
--            - Churn rule: no completed order in the last 90 days
--              (days_since_last_order > 90, i.e., last_order_date < as_of_date - 90d)
--            - Customers with 0 completed orders are reported separately as
--              'Never Purchased' so they do not distort post-purchase churn.
-- ============================================================================

-- QUERY_ID: churn_01_overall_summary
-- TITLE: Overall 90-Day Churn Summary (Network Baseline)
WITH ref AS (
    SELECT MAX(order_date) AS as_of_date
    FROM Orders
    WHERE order_status = 'Completed'
),
customer_activity AS (
    SELECT
        c.customer_id,
        MAX(CASE WHEN o.order_status = 'Completed' THEN o.order_date END) AS last_order_date,
        COUNT(CASE WHEN o.order_status = 'Completed' THEN 1 END) AS completed_orders,
        COALESCE(SUM(CASE WHEN o.order_status = 'Completed' THEN o.net_amount END), 0) AS lifetime_net_revenue
    FROM Customers c
    LEFT JOIN Orders o ON c.customer_id = o.customer_id
    GROUP BY c.customer_id
),
classified AS (
    SELECT
        ca.*,
        r.as_of_date,
        DATE(r.as_of_date, '-90 days') AS churn_cutoff_date,
        CASE
            WHEN ca.last_order_date IS NULL THEN NULL
            ELSE CAST(ROUND(julianday(r.as_of_date) - julianday(ca.last_order_date)) AS INTEGER)
        END AS days_since_last_order,
        CASE
            WHEN ca.last_order_date IS NULL THEN 'Never Purchased'
            WHEN julianday(r.as_of_date) - julianday(ca.last_order_date) > 90 THEN 'Churned'
            WHEN julianday(r.as_of_date) - julianday(ca.last_order_date) BETWEEN 61 AND 90 THEN 'At Risk (61-90d)'
            ELSE 'Active (0-60d)'
        END AS customer_status
    FROM customer_activity ca
    CROSS JOIN ref r
)
SELECT
    MAX(as_of_date) AS as_of_date,
    MAX(churn_cutoff_date) AS churn_cutoff_date,
    COUNT(*) AS total_registered_customers,
    SUM(CASE WHEN customer_status = 'Never Purchased' THEN 1 ELSE 0 END) AS never_purchased_customers,
    SUM(CASE WHEN customer_status <> 'Never Purchased' THEN 1 ELSE 0 END) AS purchasing_customers,
    SUM(CASE WHEN customer_status = 'Churned' THEN 1 ELSE 0 END) AS churned_customers,
    SUM(CASE WHEN customer_status = 'At Risk (61-90d)' THEN 1 ELSE 0 END) AS at_risk_customers,
    SUM(CASE WHEN customer_status = 'Active (0-60d)' THEN 1 ELSE 0 END) AS active_customers,
    ROUND(
        100.0 * SUM(CASE WHEN customer_status = 'Churned' THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN customer_status <> 'Never Purchased' THEN 1 ELSE 0 END), 0),
        2
    ) AS churn_rate_pct,
    ROUND(SUM(CASE WHEN customer_status = 'Churned' THEN lifetime_net_revenue ELSE 0 END), 2) AS churned_historical_revenue
FROM classified;

-- QUERY_ID: churn_02_by_region
-- TITLE: 90-Day Churn Rate Segmented by Region
WITH ref AS (
    SELECT MAX(order_date) AS as_of_date
    FROM Orders
    WHERE order_status = 'Completed'
),
customer_activity AS (
    SELECT
        c.customer_id,
        c.region_id,
        MAX(CASE WHEN o.order_status = 'Completed' THEN o.order_date END) AS last_order_date,
        COUNT(CASE WHEN o.order_status = 'Completed' THEN 1 END) AS completed_orders,
        COALESCE(SUM(CASE WHEN o.order_status = 'Completed' THEN o.net_amount END), 0) AS lifetime_net_revenue
    FROM Customers c
    LEFT JOIN Orders o ON c.customer_id = o.customer_id
    GROUP BY c.customer_id, c.region_id
),
classified AS (
    SELECT
        ca.*,
        CASE
            WHEN ca.last_order_date IS NULL THEN 'Never Purchased'
            WHEN julianday(r.as_of_date) - julianday(ca.last_order_date) > 90 THEN 'Churned'
            WHEN julianday(r.as_of_date) - julianday(ca.last_order_date) BETWEEN 61 AND 90 THEN 'At Risk'
            ELSE 'Active'
        END AS status,
        CASE
            WHEN ca.last_order_date IS NULL THEN NULL
            ELSE CAST(ROUND(julianday(r.as_of_date) - julianday(ca.last_order_date)) AS INTEGER)
        END AS days_inactive
    FROM customer_activity ca
    CROSS JOIN ref r
)
SELECT
    rg.region_name,
    SUM(CASE WHEN cl.status <> 'Never Purchased' THEN 1 ELSE 0 END) AS purchasing_customers,
    SUM(CASE WHEN cl.status = 'Churned' THEN 1 ELSE 0 END) AS churned_customers,
    SUM(CASE WHEN cl.status = 'At Risk' THEN 1 ELSE 0 END) AS at_risk_customers,
    SUM(CASE WHEN cl.status = 'Active' THEN 1 ELSE 0 END) AS active_customers,
    SUM(CASE WHEN cl.status = 'Never Purchased' THEN 1 ELSE 0 END) AS never_purchased,
    ROUND(
        100.0 * SUM(CASE WHEN cl.status = 'Churned' THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN cl.status <> 'Never Purchased' THEN 1 ELSE 0 END), 0),
        2
    ) AS churn_rate_pct,
    ROUND(AVG(CASE WHEN cl.status = 'Churned' THEN cl.days_inactive END), 1) AS avg_days_inactive_churned,
    ROUND(SUM(CASE WHEN cl.status = 'Churned' THEN cl.lifetime_net_revenue ELSE 0 END), 2) AS churned_hist_revenue,
    RANK() OVER (
        ORDER BY
            1.0 * SUM(CASE WHEN cl.status = 'Churned' THEN 1 ELSE 0 END)
            / NULLIF(SUM(CASE WHEN cl.status <> 'Never Purchased' THEN 1 ELSE 0 END), 0) DESC
    ) AS churn_rate_rank
FROM classified cl
JOIN Regions rg ON cl.region_id = rg.region_id
GROUP BY rg.region_id, rg.region_name
ORDER BY churn_rate_pct DESC;

-- QUERY_ID: churn_03_by_customer_type
-- TITLE: 90-Day Churn Rate Segmented by Customer Type
WITH ref AS (
    SELECT MAX(order_date) AS as_of_date
    FROM Orders
    WHERE order_status = 'Completed'
),
customer_activity AS (
    SELECT
        c.customer_id,
        c.customer_type,
        MAX(CASE WHEN o.order_status = 'Completed' THEN o.order_date END) AS last_order_date,
        COUNT(CASE WHEN o.order_status = 'Completed' THEN 1 END) AS completed_orders,
        COALESCE(SUM(CASE WHEN o.order_status = 'Completed' THEN o.net_amount END), 0) AS lifetime_net_revenue
    FROM Customers c
    LEFT JOIN Orders o ON c.customer_id = o.customer_id
    GROUP BY c.customer_id, c.customer_type
),
classified AS (
    SELECT
        ca.*,
        CASE
            WHEN ca.last_order_date IS NULL THEN 'Never Purchased'
            WHEN julianday(r.as_of_date) - julianday(ca.last_order_date) > 90 THEN 'Churned'
            WHEN julianday(r.as_of_date) - julianday(ca.last_order_date) BETWEEN 61 AND 90 THEN 'At Risk'
            ELSE 'Active'
        END AS status,
        CASE
            WHEN ca.last_order_date IS NULL THEN NULL
            ELSE CAST(ROUND(julianday(r.as_of_date) - julianday(ca.last_order_date)) AS INTEGER)
        END AS days_inactive
    FROM customer_activity ca
    CROSS JOIN ref r
)
SELECT
    customer_type,
    SUM(CASE WHEN status <> 'Never Purchased' THEN 1 ELSE 0 END) AS purchasing_customers,
    SUM(CASE WHEN status = 'Churned' THEN 1 ELSE 0 END) AS churned_customers,
    SUM(CASE WHEN status = 'At Risk' THEN 1 ELSE 0 END) AS at_risk_customers,
    SUM(CASE WHEN status = 'Active' THEN 1 ELSE 0 END) AS active_customers,
    SUM(CASE WHEN status = 'Never Purchased' THEN 1 ELSE 0 END) AS never_purchased,
    ROUND(
        100.0 * SUM(CASE WHEN status = 'Churned' THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN status <> 'Never Purchased' THEN 1 ELSE 0 END), 0),
        2
    ) AS churn_rate_pct,
    ROUND(AVG(CASE WHEN status = 'Churned' THEN days_inactive END), 1) AS avg_days_inactive_churned,
    ROUND(SUM(CASE WHEN status = 'Churned' THEN lifetime_net_revenue ELSE 0 END), 2) AS churned_hist_revenue
FROM classified
GROUP BY customer_type
ORDER BY churn_rate_pct DESC;

-- QUERY_ID: churn_04_by_region_and_type
-- TITLE: 90-Day Churn Rate Cross-Segmented by Region and Customer Type
WITH ref AS (
    SELECT MAX(order_date) AS as_of_date
    FROM Orders
    WHERE order_status = 'Completed'
),
customer_activity AS (
    SELECT
        c.customer_id,
        c.region_id,
        c.customer_type,
        MAX(CASE WHEN o.order_status = 'Completed' THEN o.order_date END) AS last_order_date,
        COALESCE(SUM(CASE WHEN o.order_status = 'Completed' THEN o.net_amount END), 0) AS lifetime_net_revenue
    FROM Customers c
    LEFT JOIN Orders o ON c.customer_id = o.customer_id
    GROUP BY c.customer_id, c.region_id, c.customer_type
),
classified AS (
    SELECT
        ca.*,
        CASE
            WHEN ca.last_order_date IS NULL THEN 'Never Purchased'
            WHEN julianday(r.as_of_date) - julianday(ca.last_order_date) > 90 THEN 'Churned'
            ELSE 'Retained'
        END AS status
    FROM customer_activity ca
    CROSS JOIN ref r
)
SELECT
    rg.region_name,
    cl.customer_type,
    SUM(CASE WHEN cl.status <> 'Never Purchased' THEN 1 ELSE 0 END) AS purchasing_customers,
    SUM(CASE WHEN cl.status = 'Churned' THEN 1 ELSE 0 END) AS churned_customers,
    SUM(CASE WHEN cl.status = 'Retained' THEN 1 ELSE 0 END) AS active_or_at_risk,
    ROUND(
        100.0 * SUM(CASE WHEN cl.status = 'Churned' THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN cl.status <> 'Never Purchased' THEN 1 ELSE 0 END), 0),
        2
    ) AS churn_rate_pct,
    ROUND(SUM(CASE WHEN cl.status = 'Churned' THEN cl.lifetime_net_revenue ELSE 0 END), 2) AS churned_hist_revenue,
    RANK() OVER (
        ORDER BY
            1.0 * SUM(CASE WHEN cl.status = 'Churned' THEN 1 ELSE 0 END)
            / NULLIF(SUM(CASE WHEN cl.status <> 'Never Purchased' THEN 1 ELSE 0 END), 0) DESC
    ) AS risk_rank
FROM classified cl
JOIN Regions rg ON cl.region_id = rg.region_id
GROUP BY rg.region_name, cl.customer_type
ORDER BY churn_rate_pct DESC, rg.region_name, cl.customer_type;

-- QUERY_ID: churn_05_inactivity_buckets
-- TITLE: Inactivity Recency Distribution by Customer Type
WITH ref AS (
    SELECT MAX(order_date) AS as_of_date
    FROM Orders
    WHERE order_status = 'Completed'
),
recency AS (
    SELECT
        c.customer_id,
        c.customer_type,
        MAX(o.order_date) AS last_order_date,
        CAST(ROUND(julianday(r.as_of_date) - julianday(MAX(o.order_date))) AS INTEGER) AS days_inactive
    FROM Customers c
    JOIN Orders o ON c.customer_id = o.customer_id AND o.order_status = 'Completed'
    CROSS JOIN ref r
    GROUP BY c.customer_id, c.customer_type, r.as_of_date
),
bucketed AS (
    SELECT
        customer_type,
        CASE
            WHEN days_inactive <= 30 THEN '0-30 days (Active)'
            WHEN days_inactive <= 60 THEN '31-60 days (Warm)'
            WHEN days_inactive <= 90 THEN '61-90 days (At Risk)'
            WHEN days_inactive <= 150 THEN '91-150 days (Churned)'
            WHEN days_inactive <= 240 THEN '151-240 days (Churned)'
            ELSE '241+ days (Churned)'
        END AS inactivity_bucket,
        CASE
            WHEN days_inactive <= 30 THEN 1
            WHEN days_inactive <= 60 THEN 2
            WHEN days_inactive <= 90 THEN 3
            WHEN days_inactive <= 150 THEN 4
            WHEN days_inactive <= 240 THEN 5
            ELSE 6
        END AS sort_order
    FROM recency
)
SELECT
    inactivity_bucket,
    SUM(CASE WHEN customer_type = 'Individual' THEN 1 ELSE 0 END) AS individual,
    SUM(CASE WHEN customer_type = 'Corporate' THEN 1 ELSE 0 END) AS corporate,
    SUM(CASE WHEN customer_type = 'Subscription' THEN 1 ELSE 0 END) AS subscription,
    COUNT(*) AS total_customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_buyers
FROM bucketed
GROUP BY inactivity_bucket, sort_order
ORDER BY sort_order;

-- QUERY_ID: churn_06_churned_customers_list
-- TITLE: Churned Customers List (Ordered by Historical Net Revenue)
WITH ref AS (
    SELECT MAX(order_date) AS as_of_date
    FROM Orders
    WHERE order_status = 'Completed'
),
customer_stats AS (
    SELECT
        c.customer_id,
        c.full_name,
        c.customer_type,
        rg.region_name,
        MIN(o.order_date) AS first_order_date,
        MAX(o.order_date) AS last_order_date,
        COUNT(o.order_id) AS completed_orders,
        ROUND(SUM(o.net_amount), 2) AS lifetime_net_revenue,
        CAST(ROUND(julianday(r.as_of_date) - julianday(MAX(o.order_date))) AS INTEGER) AS days_inactive
    FROM Customers c
    JOIN Regions rg ON c.region_id = rg.region_id
    JOIN Orders o ON c.customer_id = o.customer_id AND o.order_status = 'Completed'
    CROSS JOIN ref r
    GROUP BY c.customer_id, c.full_name, c.customer_type, rg.region_name, r.as_of_date
    HAVING julianday(r.as_of_date) - julianday(MAX(o.order_date)) > 90
)
SELECT
    ROW_NUMBER() OVER (ORDER BY lifetime_net_revenue DESC, days_inactive DESC) AS priority_rank,
    customer_id,
    full_name,
    region_name,
    customer_type,
    first_order_date,
    last_order_date,
    days_inactive,
    completed_orders,
    lifetime_net_revenue
FROM customer_stats
ORDER BY priority_rank;
