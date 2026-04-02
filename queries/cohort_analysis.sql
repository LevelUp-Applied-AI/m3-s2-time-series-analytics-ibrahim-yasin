-- cohort_analysis.sql
-- Customer cohorts based on first purchase month using ROW_NUMBER()

WITH ranked_orders AS (
    SELECT
        o.customer_id,
        o.order_id,
        o.order_date,
        DATE_TRUNC('month', o.order_date)::date AS order_month,
        ROW_NUMBER() OVER (
            PARTITION BY o.customer_id
            ORDER BY o.order_date
        ) AS order_rank
    FROM orders o
    WHERE o.status = 'completed'
),
first_purchase AS (
    SELECT
        customer_id,
        order_month AS cohort_month
    FROM ranked_orders
    WHERE order_rank = 1
),
customer_month_activity AS (
    SELECT DISTINCT
        o.customer_id,
        DATE_TRUNC('month', o.order_date)::date AS activity_month
    FROM orders o
    WHERE o.status = 'completed'
),
cohort_activity AS (
    SELECT
        fp.cohort_month,
        cma.customer_id,
        cma.activity_month,
        (
            EXTRACT(YEAR FROM age(cma.activity_month, fp.cohort_month)) * 12
            + EXTRACT(MONTH FROM age(cma.activity_month, fp.cohort_month))
        ) AS months_since_first_purchase
    FROM first_purchase fp
    JOIN customer_month_activity cma
      ON fp.customer_id = cma.customer_id
)

SELECT
    cohort_month,
    months_since_first_purchase,
    COUNT(DISTINCT customer_id) AS retained_customers,
    FIRST_VALUE(COUNT(DISTINCT customer_id)) OVER (
        PARTITION BY cohort_month
        ORDER BY months_since_first_purchase
    ) AS cohort_size
FROM cohort_activity
GROUP BY cohort_month, months_since_first_purchase
ORDER BY cohort_month, months_since_first_purchase;