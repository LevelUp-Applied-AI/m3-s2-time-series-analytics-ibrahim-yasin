-- trend_analysis.sql
-- Daily revenue and order trends with moving averages

/* =========================================================
   Query 1: Daily revenue and order counts
   with 7-day and 30-day moving averages
   ========================================================= */

WITH daily_metrics AS (
    SELECT
        o.order_date AS order_day,
        SUM(oi.quantity * oi.unit_price) AS daily_revenue,
        COUNT(DISTINCT o.order_id) AS daily_order_count
    FROM orders o
    JOIN order_items oi
      ON o.order_id = oi.order_id
    WHERE o.status = 'completed'
    GROUP BY 1
)

SELECT
    order_day,
    daily_revenue,
    ROUND(
        AVG(daily_revenue) OVER (
            ORDER BY order_day
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ),
        2
    ) AS moving_avg_revenue_7d,
    ROUND(
        AVG(daily_revenue) OVER (
            ORDER BY order_day
            ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
        ),
        2
    ) AS moving_avg_revenue_30d,
    daily_order_count,
    ROUND(
        AVG(daily_order_count) OVER (
            ORDER BY order_day
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ),
        2
    ) AS moving_avg_orders_7d
FROM daily_metrics
ORDER BY order_day;