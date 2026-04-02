-- growth_analysis.sql
-- Revenue and order growth analysis using window functions

/* =========================================================
   Query 1: Month-over-month revenue and order growth
   ========================================================= */

WITH monthly_metrics AS (
    SELECT
        DATE_TRUNC('month', o.order_date)::date AS period_start,
        SUM(oi.quantity * oi.unit_price) AS revenue,
        COUNT(DISTINCT o.order_id) AS order_count
    FROM orders o
    JOIN order_items oi
      ON o.order_id = oi.order_id
    WHERE o.status = 'completed'
    GROUP BY 1
)

SELECT
    period_start,
    revenue,
    LAG(revenue) OVER (ORDER BY period_start) AS prev_month_revenue,
    ROUND(
        100.0 * (revenue - LAG(revenue) OVER (ORDER BY period_start))
        / NULLIF(LAG(revenue) OVER (ORDER BY period_start), 0),
        2
    ) AS revenue_mom_growth_pct,
    order_count,
    LAG(order_count) OVER (ORDER BY period_start) AS prev_month_orders,
    ROUND(
        100.0 * (order_count - LAG(order_count) OVER (ORDER BY period_start))
        / NULLIF(LAG(order_count) OVER (ORDER BY period_start), 0),
        2
    ) AS orders_mom_growth_pct
FROM monthly_metrics
ORDER BY period_start;


/* =========================================================
   Query 2: Quarter-over-quarter revenue and order growth
   ========================================================= */

WITH quarterly_metrics AS (
    SELECT
        DATE_TRUNC('quarter', o.order_date)::date AS period_start,
        SUM(oi.quantity * oi.unit_price) AS revenue,
        COUNT(DISTINCT o.order_id) AS order_count
    FROM orders o
    JOIN order_items oi
      ON o.order_id = oi.order_id
    WHERE o.status = 'completed'
    GROUP BY 1
)

SELECT
    period_start,
    revenue,
    LAG(revenue) OVER (ORDER BY period_start) AS prev_quarter_revenue,
    ROUND(
        100.0 * (revenue - LAG(revenue) OVER (ORDER BY period_start))
        / NULLIF(LAG(revenue) OVER (ORDER BY period_start), 0),
        2
    ) AS revenue_qoq_growth_pct,
    order_count,
    LAG(order_count) OVER (ORDER BY period_start) AS prev_quarter_orders,
    ROUND(
        100.0 * (order_count - LAG(order_count) OVER (ORDER BY period_start))
        / NULLIF(LAG(order_count) OVER (ORDER BY period_start), 0),
        2
    ) AS orders_qoq_growth_pct
FROM quarterly_metrics
ORDER BY period_start;


/* =========================================================
   Query 3: Monthly revenue drivers
   Helps explain whether growth comes from:
   - more customers
   - more orders
   - higher average order value
   ========================================================= */

WITH monthly_driver_metrics AS (
    SELECT
        DATE_TRUNC('month', o.order_date)::date AS period_start,
        SUM(oi.quantity * oi.unit_price) AS revenue,
        COUNT(DISTINCT o.order_id) AS order_count,
        COUNT(DISTINCT o.customer_id) AS customer_count
    FROM orders o
    JOIN order_items oi
      ON o.order_id = oi.order_id
    WHERE o.status = 'completed'
    GROUP BY 1
),
driver_metrics AS (
    SELECT
        period_start,
        revenue,
        order_count,
        customer_count,
        ROUND(revenue / NULLIF(order_count, 0), 2) AS avg_order_value,
        ROUND(revenue / NULLIF(customer_count, 0), 2) AS revenue_per_customer
    FROM monthly_driver_metrics
)

SELECT
    period_start,
    revenue,
    order_count,
    customer_count,
    avg_order_value,
    revenue_per_customer,
    LAG(customer_count) OVER (ORDER BY period_start) AS prev_month_customers,
    ROUND(
        100.0 * (customer_count - LAG(customer_count) OVER (ORDER BY period_start))
        / NULLIF(LAG(customer_count) OVER (ORDER BY period_start), 0),
        2
    ) AS customer_mom_growth_pct,
    LAG(avg_order_value) OVER (ORDER BY period_start) AS prev_month_aov,
    ROUND(
        100.0 * (avg_order_value - LAG(avg_order_value) OVER (ORDER BY period_start))
        / NULLIF(LAG(avg_order_value) OVER (ORDER BY period_start), 0),
        2
    ) AS aov_mom_growth_pct,
    LAG(revenue_per_customer) OVER (ORDER BY period_start) AS prev_month_revenue_per_customer,
    ROUND(
        100.0 * (
            revenue_per_customer
            - LAG(revenue_per_customer) OVER (ORDER BY period_start)
        )
        / NULLIF(LAG(revenue_per_customer) OVER (ORDER BY period_start), 0),
        2
    ) AS revenue_per_customer_mom_growth_pct
FROM driver_metrics
ORDER BY period_start;