-- ============================================================================
-- Project  : Customer Retention Queries — Food & Beverage (Part 2)
-- File     : 07_cohort_retention_analysis.sql
-- Purpose  : Monthly first-purchase cohort retention matrix (counts & %),
--            plus mature-cohort weighted retention segmented by region,
--            customer type, and region x customer type.
-- Dialect  : SQLite 3.45+
-- Rules    : - Cohort month = month of customer's FIRST 'Completed' order.
--            - Month index k = months elapsed since cohort month (0, 1, 2...).
--            - Aggregate curves (M1..M6) only include cohorts that have
--              matured through month k relative to MAX(order_date) so recent
--              cohorts do not artificially depress retention rates.
-- ============================================================================

-- QUERY_ID: cohort_01_overall_matrix_pct
-- TITLE: Overall Monthly Cohort Retention Matrix (% Retained, M0-M11)
WITH ref AS (
    SELECT
        CAST(strftime('%Y', MAX(order_date)) AS INTEGER) * 12
        + CAST(strftime('%m', MAX(order_date)) AS INTEGER) AS max_ym_num
    FROM Orders
    WHERE order_status = 'Completed'
),
first_purchase AS (
    SELECT
        customer_id,
        MIN(order_date) AS first_order_date,
        strftime('%Y-%m', MIN(order_date)) AS cohort_month,
        CAST(strftime('%Y', MIN(order_date)) AS INTEGER) * 12
        + CAST(strftime('%m', MIN(order_date)) AS INTEGER) AS cohort_ym_num
    FROM Orders
    WHERE order_status = 'Completed'
    GROUP BY customer_id
),
cohort_activity AS (
    SELECT DISTINCT
        fp.cohort_month,
        fp.cohort_ym_num,
        o.customer_id,
        (CAST(strftime('%Y', o.order_date) AS INTEGER) * 12
         + CAST(strftime('%m', o.order_date) AS INTEGER)) - fp.cohort_ym_num AS month_index
    FROM first_purchase fp
    JOIN Orders o ON fp.customer_id = o.customer_id AND o.order_status = 'Completed'
),
cohort_sizes AS (
    SELECT
        cohort_month,
        cohort_ym_num,
        COUNT(DISTINCT customer_id) AS cohort_size
    FROM first_purchase
    GROUP BY cohort_month, cohort_ym_num
),
agg AS (
    SELECT
        ca.cohort_month,
        cs.cohort_ym_num,
        cs.cohort_size,
        ca.month_index,
        COUNT(DISTINCT ca.customer_id) AS active_customers
    FROM cohort_activity ca
    JOIN cohort_sizes cs ON ca.cohort_month = cs.cohort_month
    GROUP BY ca.cohort_month, cs.cohort_ym_num, cs.cohort_size, ca.month_index
)
SELECT
    a.cohort_month,
    a.cohort_size,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 0  THEN ROUND(100.0 * COALESCE(MAX(CASE WHEN a.month_index = 0  THEN a.active_customers END), 0) / a.cohort_size, 1) END AS M0,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 1  THEN ROUND(100.0 * COALESCE(MAX(CASE WHEN a.month_index = 1  THEN a.active_customers END), 0) / a.cohort_size, 1) END AS M1,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 2  THEN ROUND(100.0 * COALESCE(MAX(CASE WHEN a.month_index = 2  THEN a.active_customers END), 0) / a.cohort_size, 1) END AS M2,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 3  THEN ROUND(100.0 * COALESCE(MAX(CASE WHEN a.month_index = 3  THEN a.active_customers END), 0) / a.cohort_size, 1) END AS M3,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 4  THEN ROUND(100.0 * COALESCE(MAX(CASE WHEN a.month_index = 4  THEN a.active_customers END), 0) / a.cohort_size, 1) END AS M4,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 5  THEN ROUND(100.0 * COALESCE(MAX(CASE WHEN a.month_index = 5  THEN a.active_customers END), 0) / a.cohort_size, 1) END AS M5,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 6  THEN ROUND(100.0 * COALESCE(MAX(CASE WHEN a.month_index = 6  THEN a.active_customers END), 0) / a.cohort_size, 1) END AS M6,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 7  THEN ROUND(100.0 * COALESCE(MAX(CASE WHEN a.month_index = 7  THEN a.active_customers END), 0) / a.cohort_size, 1) END AS M7,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 8  THEN ROUND(100.0 * COALESCE(MAX(CASE WHEN a.month_index = 8  THEN a.active_customers END), 0) / a.cohort_size, 1) END AS M8,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 9  THEN ROUND(100.0 * COALESCE(MAX(CASE WHEN a.month_index = 9  THEN a.active_customers END), 0) / a.cohort_size, 1) END AS M9,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 10 THEN ROUND(100.0 * COALESCE(MAX(CASE WHEN a.month_index = 10 THEN a.active_customers END), 0) / a.cohort_size, 1) END AS M10,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 11 THEN ROUND(100.0 * COALESCE(MAX(CASE WHEN a.month_index = 11 THEN a.active_customers END), 0) / a.cohort_size, 1) END AS M11
FROM agg a
CROSS JOIN ref r
GROUP BY a.cohort_month, a.cohort_ym_num, a.cohort_size, r.max_ym_num
ORDER BY a.cohort_month;

-- QUERY_ID: cohort_02_overall_matrix_counts
-- TITLE: Overall Monthly Cohort Retention Matrix (Active Customer Counts, M0-M11)
WITH ref AS (
    SELECT
        CAST(strftime('%Y', MAX(order_date)) AS INTEGER) * 12
        + CAST(strftime('%m', MAX(order_date)) AS INTEGER) AS max_ym_num
    FROM Orders
    WHERE order_status = 'Completed'
),
first_purchase AS (
    SELECT
        customer_id,
        strftime('%Y-%m', MIN(order_date)) AS cohort_month,
        CAST(strftime('%Y', MIN(order_date)) AS INTEGER) * 12
        + CAST(strftime('%m', MIN(order_date)) AS INTEGER) AS cohort_ym_num
    FROM Orders
    WHERE order_status = 'Completed'
    GROUP BY customer_id
),
cohort_activity AS (
    SELECT DISTINCT
        fp.cohort_month,
        fp.cohort_ym_num,
        o.customer_id,
        (CAST(strftime('%Y', o.order_date) AS INTEGER) * 12
         + CAST(strftime('%m', o.order_date) AS INTEGER)) - fp.cohort_ym_num AS month_index
    FROM first_purchase fp
    JOIN Orders o ON fp.customer_id = o.customer_id AND o.order_status = 'Completed'
),
agg AS (
    SELECT
        cohort_month,
        cohort_ym_num,
        month_index,
        COUNT(DISTINCT customer_id) AS active_customers
    FROM cohort_activity
    GROUP BY cohort_month, cohort_ym_num, month_index
)
SELECT
    a.cohort_month,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 0  THEN COALESCE(MAX(CASE WHEN a.month_index = 0  THEN a.active_customers END), 0) END AS M0,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 1  THEN COALESCE(MAX(CASE WHEN a.month_index = 1  THEN a.active_customers END), 0) END AS M1,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 2  THEN COALESCE(MAX(CASE WHEN a.month_index = 2  THEN a.active_customers END), 0) END AS M2,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 3  THEN COALESCE(MAX(CASE WHEN a.month_index = 3  THEN a.active_customers END), 0) END AS M3,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 4  THEN COALESCE(MAX(CASE WHEN a.month_index = 4  THEN a.active_customers END), 0) END AS M4,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 5  THEN COALESCE(MAX(CASE WHEN a.month_index = 5  THEN a.active_customers END), 0) END AS M5,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 6  THEN COALESCE(MAX(CASE WHEN a.month_index = 6  THEN a.active_customers END), 0) END AS M6,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 7  THEN COALESCE(MAX(CASE WHEN a.month_index = 7  THEN a.active_customers END), 0) END AS M7,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 8  THEN COALESCE(MAX(CASE WHEN a.month_index = 8  THEN a.active_customers END), 0) END AS M8,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 9  THEN COALESCE(MAX(CASE WHEN a.month_index = 9  THEN a.active_customers END), 0) END AS M9,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 10 THEN COALESCE(MAX(CASE WHEN a.month_index = 10 THEN a.active_customers END), 0) END AS M10,
    CASE WHEN (r.max_ym_num - a.cohort_ym_num) >= 11 THEN COALESCE(MAX(CASE WHEN a.month_index = 11 THEN a.active_customers END), 0) END AS M11
FROM agg a
CROSS JOIN ref r
GROUP BY a.cohort_month, a.cohort_ym_num, r.max_ym_num
ORDER BY a.cohort_month;

-- QUERY_ID: cohort_03_retention_by_region
-- TITLE: Weighted Cohort Retention Curve Segmented by Region (Mature Cohorts, M0-M6)
WITH ref AS (
    SELECT
        CAST(strftime('%Y', MAX(order_date)) AS INTEGER) * 12
        + CAST(strftime('%m', MAX(order_date)) AS INTEGER) AS max_ym_num
    FROM Orders
    WHERE order_status = 'Completed'
),
months(month_index) AS (
    VALUES (0), (1), (2), (3), (4), (5), (6)
),
first_purchase AS (
    SELECT
        c.customer_id,
        rg.region_name,
        CAST(strftime('%Y', MIN(o.order_date)) AS INTEGER) * 12
        + CAST(strftime('%m', MIN(o.order_date)) AS INTEGER) AS cohort_ym_num
    FROM Customers c
    JOIN Regions rg ON c.region_id = rg.region_id
    JOIN Orders o ON c.customer_id = o.customer_id AND o.order_status = 'Completed'
    GROUP BY c.customer_id, rg.region_name
),
active_offsets AS (
    SELECT DISTINCT
        fp.customer_id,
        (CAST(strftime('%Y', o.order_date) AS INTEGER) * 12
         + CAST(strftime('%m', o.order_date) AS INTEGER)) - fp.cohort_ym_num AS month_index
    FROM first_purchase fp
    JOIN Orders o ON fp.customer_id = o.customer_id AND o.order_status = 'Completed'
),
eligible AS (
    SELECT
        fp.region_name,
        m.month_index,
        fp.customer_id,
        CASE WHEN ao.customer_id IS NOT NULL THEN 1 ELSE 0 END AS is_retained
    FROM first_purchase fp
    CROSS JOIN ref r
    JOIN months m ON (r.max_ym_num - fp.cohort_ym_num) >= m.month_index
    LEFT JOIN active_offsets ao
        ON fp.customer_id = ao.customer_id AND m.month_index = ao.month_index
)
SELECT
    region_name,
    COUNT(CASE WHEN month_index = 0 THEN 1 END) AS total_buyers,
    ROUND(100.0 * SUM(CASE WHEN month_index = 0 THEN is_retained END) / NULLIF(COUNT(CASE WHEN month_index = 0 THEN 1 END), 0), 1) AS M0_pct,
    ROUND(100.0 * SUM(CASE WHEN month_index = 1 THEN is_retained END) / NULLIF(COUNT(CASE WHEN month_index = 1 THEN 1 END), 0), 1) AS M1_pct,
    ROUND(100.0 * SUM(CASE WHEN month_index = 2 THEN is_retained END) / NULLIF(COUNT(CASE WHEN month_index = 2 THEN 1 END), 0), 1) AS M2_pct,
    ROUND(100.0 * SUM(CASE WHEN month_index = 3 THEN is_retained END) / NULLIF(COUNT(CASE WHEN month_index = 3 THEN 1 END), 0), 1) AS M3_pct,
    ROUND(100.0 * SUM(CASE WHEN month_index = 4 THEN is_retained END) / NULLIF(COUNT(CASE WHEN month_index = 4 THEN 1 END), 0), 1) AS M4_pct,
    ROUND(100.0 * SUM(CASE WHEN month_index = 5 THEN is_retained END) / NULLIF(COUNT(CASE WHEN month_index = 5 THEN 1 END), 0), 1) AS M5_pct,
    ROUND(100.0 * SUM(CASE WHEN month_index = 6 THEN is_retained END) / NULLIF(COUNT(CASE WHEN month_index = 6 THEN 1 END), 0), 1) AS M6_pct,
    RANK() OVER (
        ORDER BY 1.0 * SUM(CASE WHEN month_index = 3 THEN is_retained END)
        / NULLIF(COUNT(CASE WHEN month_index = 3 THEN 1 END), 0) DESC
    ) AS M3_rank
FROM eligible
GROUP BY region_name
ORDER BY M3_pct DESC;

-- QUERY_ID: cohort_04_retention_by_customer_type
-- TITLE: Weighted Cohort Retention Curve Segmented by Customer Type (Mature Cohorts, M0-M6)
WITH ref AS (
    SELECT
        CAST(strftime('%Y', MAX(order_date)) AS INTEGER) * 12
        + CAST(strftime('%m', MAX(order_date)) AS INTEGER) AS max_ym_num
    FROM Orders
    WHERE order_status = 'Completed'
),
months(month_index) AS (
    VALUES (0), (1), (2), (3), (4), (5), (6)
),
first_purchase AS (
    SELECT
        c.customer_id,
        c.customer_type,
        CAST(strftime('%Y', MIN(o.order_date)) AS INTEGER) * 12
        + CAST(strftime('%m', MIN(o.order_date)) AS INTEGER) AS cohort_ym_num
    FROM Customers c
    JOIN Orders o ON c.customer_id = o.customer_id AND o.order_status = 'Completed'
    GROUP BY c.customer_id, c.customer_type
),
active_offsets AS (
    SELECT DISTINCT
        fp.customer_id,
        (CAST(strftime('%Y', o.order_date) AS INTEGER) * 12
         + CAST(strftime('%m', o.order_date) AS INTEGER)) - fp.cohort_ym_num AS month_index
    FROM first_purchase fp
    JOIN Orders o ON fp.customer_id = o.customer_id AND o.order_status = 'Completed'
),
eligible AS (
    SELECT
        fp.customer_type,
        m.month_index,
        fp.customer_id,
        CASE WHEN ao.customer_id IS NOT NULL THEN 1 ELSE 0 END AS is_retained
    FROM first_purchase fp
    CROSS JOIN ref r
    JOIN months m ON (r.max_ym_num - fp.cohort_ym_num) >= m.month_index
    LEFT JOIN active_offsets ao
        ON fp.customer_id = ao.customer_id AND m.month_index = ao.month_index
)
SELECT
    customer_type,
    COUNT(CASE WHEN month_index = 0 THEN 1 END) AS total_buyers,
    ROUND(100.0 * SUM(CASE WHEN month_index = 0 THEN is_retained END) / NULLIF(COUNT(CASE WHEN month_index = 0 THEN 1 END), 0), 1) AS M0_pct,
    ROUND(100.0 * SUM(CASE WHEN month_index = 1 THEN is_retained END) / NULLIF(COUNT(CASE WHEN month_index = 1 THEN 1 END), 0), 1) AS M1_pct,
    ROUND(100.0 * SUM(CASE WHEN month_index = 2 THEN is_retained END) / NULLIF(COUNT(CASE WHEN month_index = 2 THEN 1 END), 0), 1) AS M2_pct,
    ROUND(100.0 * SUM(CASE WHEN month_index = 3 THEN is_retained END) / NULLIF(COUNT(CASE WHEN month_index = 3 THEN 1 END), 0), 1) AS M3_pct,
    ROUND(100.0 * SUM(CASE WHEN month_index = 4 THEN is_retained END) / NULLIF(COUNT(CASE WHEN month_index = 4 THEN 1 END), 0), 1) AS M4_pct,
    ROUND(100.0 * SUM(CASE WHEN month_index = 5 THEN is_retained END) / NULLIF(COUNT(CASE WHEN month_index = 5 THEN 1 END), 0), 1) AS M5_pct,
    ROUND(100.0 * SUM(CASE WHEN month_index = 6 THEN is_retained END) / NULLIF(COUNT(CASE WHEN month_index = 6 THEN 1 END), 0), 1) AS M6_pct
FROM eligible
GROUP BY customer_type
ORDER BY M3_pct DESC;

-- QUERY_ID: cohort_05_retention_by_region_and_type
-- TITLE: Weighted Cohort Retention Cross-Segmented by Region x Customer Type (M1, M2, M3, M6)
WITH ref AS (
    SELECT
        CAST(strftime('%Y', MAX(order_date)) AS INTEGER) * 12
        + CAST(strftime('%m', MAX(order_date)) AS INTEGER) AS max_ym_num
    FROM Orders
    WHERE order_status = 'Completed'
),
months(month_index) AS (
    VALUES (0), (1), (2), (3), (6)
),
first_purchase AS (
    SELECT
        c.customer_id,
        rg.region_name,
        c.customer_type,
        CAST(strftime('%Y', MIN(o.order_date)) AS INTEGER) * 12
        + CAST(strftime('%m', MIN(o.order_date)) AS INTEGER) AS cohort_ym_num
    FROM Customers c
    JOIN Regions rg ON c.region_id = rg.region_id
    JOIN Orders o ON c.customer_id = o.customer_id AND o.order_status = 'Completed'
    GROUP BY c.customer_id, rg.region_name, c.customer_type
),
active_offsets AS (
    SELECT DISTINCT
        fp.customer_id,
        (CAST(strftime('%Y', o.order_date) AS INTEGER) * 12
         + CAST(strftime('%m', o.order_date) AS INTEGER)) - fp.cohort_ym_num AS month_index
    FROM first_purchase fp
    JOIN Orders o ON fp.customer_id = o.customer_id AND o.order_status = 'Completed'
),
eligible AS (
    SELECT
        fp.region_name,
        fp.customer_type,
        m.month_index,
        fp.customer_id,
        CASE WHEN ao.customer_id IS NOT NULL THEN 1 ELSE 0 END AS is_retained
    FROM first_purchase fp
    CROSS JOIN ref r
    JOIN months m ON (r.max_ym_num - fp.cohort_ym_num) >= m.month_index
    LEFT JOIN active_offsets ao
        ON fp.customer_id = ao.customer_id AND m.month_index = ao.month_index
)
SELECT
    region_name,
    customer_type,
    COUNT(CASE WHEN month_index = 0 THEN 1 END) AS total_buyers,
    COUNT(CASE WHEN month_index = 1 THEN 1 END) AS eligible_M1,
    ROUND(100.0 * SUM(CASE WHEN month_index = 1 THEN is_retained END) / NULLIF(COUNT(CASE WHEN month_index = 1 THEN 1 END), 0), 1) AS M1_pct,
    ROUND(100.0 * SUM(CASE WHEN month_index = 2 THEN is_retained END) / NULLIF(COUNT(CASE WHEN month_index = 2 THEN 1 END), 0), 1) AS M2_pct,
    COUNT(CASE WHEN month_index = 3 THEN 1 END) AS eligible_M3,
    ROUND(100.0 * SUM(CASE WHEN month_index = 3 THEN is_retained END) / NULLIF(COUNT(CASE WHEN month_index = 3 THEN 1 END), 0), 1) AS M3_pct,
    COUNT(CASE WHEN month_index = 6 THEN 1 END) AS eligible_M6,
    ROUND(100.0 * SUM(CASE WHEN month_index = 6 THEN is_retained END) / NULLIF(COUNT(CASE WHEN month_index = 6 THEN 1 END), 0), 1) AS M6_pct,
    RANK() OVER (
        ORDER BY 1.0 * SUM(CASE WHEN month_index = 3 THEN is_retained END)
        / NULLIF(COUNT(CASE WHEN month_index = 3 THEN 1 END), 0) DESC
    ) AS M3_rank
FROM eligible
GROUP BY region_name, customer_type
ORDER BY M3_pct DESC, region_name, customer_type;

-- QUERY_ID: cohort_06_quarterly_by_region_long
-- TITLE: Quarterly Cohort Retention Detail by Region (Tidy Long Format, M0-M6)
WITH ref AS (
    SELECT
        CAST(strftime('%Y', MAX(order_date)) AS INTEGER) * 12
        + CAST(strftime('%m', MAX(order_date)) AS INTEGER) AS max_ym_num
    FROM Orders
    WHERE order_status = 'Completed'
),
first_purchase AS (
    SELECT
        c.customer_id,
        rg.region_name,
        MIN(o.order_date) AS first_order_date,
        strftime('%Y', MIN(o.order_date)) || '-Q' || ((CAST(strftime('%m', MIN(o.order_date)) AS INTEGER) - 1) / 3 + 1) AS cohort_quarter,
        CAST(strftime('%Y', MIN(o.order_date)) AS INTEGER) * 12
        + CAST(strftime('%m', MIN(o.order_date)) AS INTEGER) AS cohort_ym_num
    FROM Customers c
    JOIN Regions rg ON c.region_id = rg.region_id
    JOIN Orders o ON c.customer_id = o.customer_id AND o.order_status = 'Completed'
    GROUP BY c.customer_id, rg.region_name
),
months(month_index) AS (
    VALUES (0), (1), (2), (3), (4), (5), (6)
),
active_offsets AS (
    SELECT DISTINCT
        fp.customer_id,
        (CAST(strftime('%Y', o.order_date) AS INTEGER) * 12
         + CAST(strftime('%m', o.order_date) AS INTEGER)) - fp.cohort_ym_num AS month_index
    FROM first_purchase fp
    JOIN Orders o ON fp.customer_id = o.customer_id AND o.order_status = 'Completed'
)
SELECT
    fp.cohort_quarter,
    fp.region_name,
    m.month_index,
    COUNT(*) AS eligible_customers,
    SUM(CASE WHEN ao.customer_id IS NOT NULL THEN 1 ELSE 0 END) AS active_customers,
    ROUND(100.0 * SUM(CASE WHEN ao.customer_id IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 1) AS retention_pct
FROM first_purchase fp
CROSS JOIN ref r
JOIN months m ON (r.max_ym_num - fp.cohort_ym_num) >= m.month_index
LEFT JOIN active_offsets ao
    ON fp.customer_id = ao.customer_id AND m.month_index = ao.month_index
GROUP BY fp.cohort_quarter, fp.region_name, m.month_index
ORDER BY fp.cohort_quarter, fp.region_name, m.month_index;

-- QUERY_ID: cohort_07_monthly_by_customer_type_long
-- TITLE: Monthly Cohort Retention Detail by Customer Type (Tidy Long Format, M0-M6)
WITH ref AS (
    SELECT
        CAST(strftime('%Y', MAX(order_date)) AS INTEGER) * 12
        + CAST(strftime('%m', MAX(order_date)) AS INTEGER) AS max_ym_num
    FROM Orders
    WHERE order_status = 'Completed'
),
first_purchase AS (
    SELECT
        c.customer_id,
        c.customer_type,
        strftime('%Y-%m', MIN(o.order_date)) AS cohort_month,
        CAST(strftime('%Y', MIN(o.order_date)) AS INTEGER) * 12
        + CAST(strftime('%m', MIN(o.order_date)) AS INTEGER) AS cohort_ym_num
    FROM Customers c
    JOIN Orders o ON c.customer_id = o.customer_id AND o.order_status = 'Completed'
    GROUP BY c.customer_id, c.customer_type
),
months(month_index) AS (
    VALUES (0), (1), (2), (3), (4), (5), (6)
),
active_offsets AS (
    SELECT DISTINCT
        fp.customer_id,
        (CAST(strftime('%Y', o.order_date) AS INTEGER) * 12
         + CAST(strftime('%m', o.order_date) AS INTEGER)) - fp.cohort_ym_num AS month_index
    FROM first_purchase fp
    JOIN Orders o ON fp.customer_id = o.customer_id AND o.order_status = 'Completed'
)
SELECT
    fp.cohort_month,
    fp.customer_type,
    m.month_index,
    COUNT(*) AS eligible_customers,
    SUM(CASE WHEN ao.customer_id IS NOT NULL THEN 1 ELSE 0 END) AS active_customers,
    ROUND(100.0 * SUM(CASE WHEN ao.customer_id IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 1) AS retention_pct
FROM first_purchase fp
CROSS JOIN ref r
JOIN months m ON (r.max_ym_num - fp.cohort_ym_num) >= m.month_index
LEFT JOIN active_offsets ao
    ON fp.customer_id = ao.customer_id AND m.month_index = ao.month_index
GROUP BY fp.cohort_month, fp.customer_type, m.month_index
ORDER BY fp.cohort_month, fp.customer_type, m.month_index;
