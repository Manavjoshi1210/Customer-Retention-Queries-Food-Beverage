-- ============================================================================
-- Project  : Cloud Kitchen Network - Customer Retention Analytics (Stage 1)
-- File     : 04_verify_data.sql
-- Purpose  : Data load verification, referential integrity, and quality checks
-- Dialect  : SQLite 3.45+ (ANSI SQL queries)
-- ============================================================================

PRAGMA foreign_keys = ON;

-- 1. Row counts per table
SELECT '1_ROW_COUNTS' AS check_name, 'Regions' AS table_name, COUNT(*) AS row_count FROM Regions
UNION ALL
SELECT '1_ROW_COUNTS', 'Outlets',   COUNT(*) FROM Outlets
UNION ALL
SELECT '1_ROW_COUNTS', 'Customers', COUNT(*) FROM Customers
UNION ALL
SELECT '1_ROW_COUNTS', 'Orders',    COUNT(*) FROM Orders;

-- 2. Foreign key integrity check (SQLite native pragma — expects 0 rows)
PRAGMA foreign_key_check;

-- 3. Explicit orphan-record checks across all FK relationships (expects all 0)
SELECT 'outlets_missing_region'   AS fk_check, COUNT(*) AS orphan_count
FROM Outlets o
LEFT JOIN Regions r ON o.region_id = r.region_id
WHERE r.region_id IS NULL
UNION ALL
SELECT 'customers_missing_region', COUNT(*)
FROM Customers c
LEFT JOIN Regions r ON c.region_id = r.region_id
WHERE r.region_id IS NULL
UNION ALL
SELECT 'orders_missing_customer',  COUNT(*)
FROM Orders o
LEFT JOIN Customers c ON o.customer_id = c.customer_id
WHERE c.customer_id IS NULL
UNION ALL
SELECT 'orders_missing_outlet',    COUNT(*)
FROM Orders o
LEFT JOIN Outlets ot ON o.outlet_id = ot.outlet_id
WHERE ot.outlet_id IS NULL;

-- 4. Null audit on critical business columns (expects all 0)
SELECT
    SUM(CASE WHEN region_name IS NULL THEN 1 ELSE 0 END) AS null_region_names
FROM Regions;

SELECT
    SUM(CASE WHEN outlet_code IS NULL THEN 1 ELSE 0 END) AS null_outlet_codes,
    SUM(CASE WHEN city IS NULL THEN 1 ELSE 0 END)        AS null_cities,
    SUM(CASE WHEN region_id IS NULL THEN 1 ELSE 0 END)   AS null_region_ids
FROM Outlets;

SELECT
    SUM(CASE WHEN full_name IS NULL THEN 1 ELSE 0 END)     AS null_names,
    SUM(CASE WHEN email IS NULL THEN 1 ELSE 0 END)         AS null_emails,
    SUM(CASE WHEN customer_type IS NULL THEN 1 ELSE 0 END) AS null_customer_types,
    SUM(CASE WHEN region_id IS NULL THEN 1 ELSE 0 END)     AS null_region_ids,
    SUM(CASE WHEN signup_date IS NULL THEN 1 ELSE 0 END)   AS null_signup_dates
FROM Customers;

SELECT
    SUM(CASE WHEN customer_id IS NULL THEN 1 ELSE 0 END)  AS null_customer_ids,
    SUM(CASE WHEN outlet_id IS NULL THEN 1 ELSE 0 END)    AS null_outlet_ids,
    SUM(CASE WHEN order_date IS NULL THEN 1 ELSE 0 END)   AS null_order_dates,
    SUM(CASE WHEN order_amount IS NULL THEN 1 ELSE 0 END) AS null_order_amounts,
    SUM(CASE WHEN net_amount IS NULL THEN 1 ELSE 0 END)   AS null_net_amounts,
    SUM(CASE WHEN order_status IS NULL THEN 1 ELSE 0 END) AS null_order_statuses
FROM Orders;

-- 5. Outlets per region (confirms 12 total outlets, 3 per region)
SELECT
    r.region_id,
    r.region_name,
    COUNT(o.outlet_id) AS outlet_count,
    GROUP_CONCAT(o.outlet_code, ', ') AS outlet_codes
FROM Regions r
LEFT JOIN Outlets o ON r.region_id = o.region_id
GROUP BY r.region_id, r.region_name
ORDER BY r.region_id;

-- 6. Date ranges and temporal consistency checks (expects 0 anomalies)
SELECT
    MIN(signup_date) AS min_signup_date,
    MAX(signup_date) AS max_signup_date
FROM Customers;

SELECT
    MIN(order_date) AS min_order_date,
    MAX(order_date) AS max_order_date,
    COUNT(DISTINCT strftime('%Y-%m', order_date)) AS distinct_order_months
FROM Orders;

SELECT
    SUM(CASE WHEN o.order_date < c.signup_date THEN 1 ELSE 0 END) AS orders_before_signup,
    SUM(CASE WHEN o.order_date < ot.opened_date THEN 1 ELSE 0 END) AS orders_before_outlet_open,
    SUM(CASE WHEN ABS(o.net_amount - (o.order_amount - o.discount_amount)) >= 0.01 THEN 1 ELSE 0 END) AS net_math_errors
FROM Orders o
JOIN Customers c  ON o.customer_id = c.customer_id
JOIN Outlets   ot ON o.outlet_id = ot.outlet_id;

-- 7. Customers segmented by Region and Customer Type
SELECT
    r.region_name,
    c.customer_type,
    COUNT(*) AS customer_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_total
FROM Customers c
JOIN Regions r ON c.region_id = r.region_id
GROUP BY r.region_name, c.customer_type
ORDER BY r.region_name, c.customer_type;

-- 8. Order status breakdown and revenue summary
SELECT
    order_status,
    COUNT(*) AS order_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_orders,
    ROUND(SUM(order_amount), 2)    AS gross_amount,
    ROUND(SUM(discount_amount), 2) AS total_discounts,
    ROUND(SUM(net_amount), 2)      AS net_amount,
    ROUND(AVG(net_amount), 2)      AS avg_net_order_value
FROM Orders
GROUP BY order_status
ORDER BY order_count DESC;

-- 9. Completed orders and net revenue by Region and Customer Type
SELECT
    r.region_name,
    c.customer_type,
    COUNT(o.order_id) AS completed_orders,
    COUNT(DISTINCT o.customer_id) AS ordering_customers,
    ROUND(SUM(o.net_amount), 2) AS net_revenue,
    ROUND(AVG(o.net_amount), 2) AS avg_order_value
FROM Orders o
JOIN Customers c ON o.customer_id = c.customer_id
JOIN Regions   r ON c.region_id = r.region_id
WHERE o.order_status = 'Completed'
GROUP BY r.region_name, c.customer_type
ORDER BY r.region_name, c.customer_type;

-- 10. Order count per outlet (verifies all 12 outlets are active with data)
SELECT
    ot.outlet_code,
    ot.outlet_name,
    ot.city,
    r.region_name,
    COUNT(o.order_id) AS total_orders,
    SUM(CASE WHEN o.order_status = 'Completed' THEN 1 ELSE 0 END) AS completed_orders,
    ROUND(SUM(CASE WHEN o.order_status = 'Completed' THEN o.net_amount ELSE 0 END), 2) AS completed_net_revenue
FROM Outlets ot
JOIN Regions r ON ot.region_id = r.region_id
LEFT JOIN Orders o ON ot.outlet_id = o.outlet_id
GROUP BY ot.outlet_id, ot.outlet_code, ot.outlet_name, ot.city, r.region_name
ORDER BY ot.outlet_id;

-- 11. Customer completed-order frequency distribution (readiness check for Stage 2)
WITH customer_orders AS (
    SELECT
        c.customer_id,
        SUM(CASE WHEN o.order_status = 'Completed' THEN 1 ELSE 0 END) AS completed_orders
    FROM Customers c
    LEFT JOIN Orders o ON c.customer_id = o.customer_id
    GROUP BY c.customer_id
)
SELECT
    CASE
        WHEN completed_orders = 0 THEN '0 (No Completed Orders)'
        WHEN completed_orders = 1 THEN '1 (One-time Buyer)'
        WHEN completed_orders BETWEEN 2 AND 4 THEN '2-4 Orders'
        WHEN completed_orders BETWEEN 5 AND 9 THEN '5-9 Orders'
        ELSE '10+ Orders'
    END AS order_bucket,
    COUNT(*) AS customer_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_customers
FROM customer_orders
GROUP BY order_bucket
ORDER BY MIN(completed_orders);

-- 12. Sample joined records across all 4 tables
SELECT
    o.order_id,
    o.order_date,
    c.full_name,
    c.customer_type,
    r.region_name AS customer_region,
    ot.outlet_code,
    ot.city AS outlet_city,
    o.items_count,
    o.net_amount,
    o.order_status
FROM Orders o
JOIN Customers c  ON o.customer_id = c.customer_id
JOIN Outlets   ot ON o.outlet_id = ot.outlet_id
JOIN Regions   r  ON c.region_id = r.region_id
ORDER BY o.order_date DESC, o.order_id DESC
LIMIT 10;
