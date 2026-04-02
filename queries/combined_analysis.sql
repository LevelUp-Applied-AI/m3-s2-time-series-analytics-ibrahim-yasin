-- combined_analysis.sql
-- Two analyses that combine multiple window functions in one file

/* =========================================================
   Query 1: Category monthly performance
   Combines:
   - SUM() OVER() for monthly revenue share
   - RANK() for monthly category ranking
   - AVG() OVER() for 3-month moving average
   - LAG() for month-over-month growth
   ========================================================= */

WITH category_monthly_revenue AS (
    SELECT
        DATE_TRUNC('month', o.order_date)::date AS month_start,
        p.category,
        SUM(oi.quantity * oi.unit_price) AS category_revenue
    FROM orders o
    JOIN order_items oi
      ON o.order_id = oi.order_id
    JOIN products p
      ON oi.product_id = p.product_id
    WHERE o.status = 'completed'
    GROUP BY 1, 2
)

SELECT
    month_start,
    category,
    category_revenue,
    ROUND(
        100.0 * category_revenue
        / NULLIF(SUM(category_revenue) OVER (PARTITION BY month_start), 0),
        2
    ) AS revenue_share_pct,
    RANK() OVER (
        PARTITION BY month_start
        ORDER BY category_revenue DESC
    ) AS category_rank,
    ROUND(
        AVG(category_revenue) OVER (
            PARTITION BY category
            ORDER BY month_start
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
        ),
        2
    ) AS moving_avg_3mo,
    LAG(category_revenue) OVER (
        PARTITION BY category
        ORDER BY month_start
    ) AS prev_month_revenue,
    ROUND(
        100.0 * (
            category_revenue
            - LAG(category_revenue) OVER (
                PARTITION BY category
                ORDER BY month_start
            )
        )
        / NULLIF(
            LAG(category_revenue) OVER (
                PARTITION BY category
                ORDER BY month_start
            ), 0
        ),
        2
    ) AS mom_growth_pct
FROM category_monthly_revenue
ORDER BY month_start, category_rank;


/* =========================================================
   Query 2: Cohort retention with prior-period change
   Combines:
   - ROW_NUMBER() to define first purchase
   - FIRST_VALUE() for cohort size
   - LAG() for retention change vs prior month
   ========================================================= */

WITH ranked_orders AS (
    SELECT
        o.customer_id,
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
customer_activity AS (
    SELECT DISTINCT
        o.customer_id,
        DATE_TRUNC('month', o.order_date)::date AS activity_month
    FROM orders o
    WHERE o.status = 'completed'
),
cohort_retention_base AS (
    SELECT
        fp.cohort_month,
        ca.customer_id,
        ca.activity_month,
        (
            EXTRACT(YEAR FROM age(ca.activity_month, fp.cohort_month)) * 12
            + EXTRACT(MONTH FROM age(ca.activity_month, fp.cohort_month))
        ) AS months_since_first_purchase
    FROM first_purchase fp
    JOIN customer_activity ca
      ON fp.customer_id = ca.customer_id
),
cohort_counts AS (
    SELECT
        cohort_month,
        months_since_first_purchase,
        COUNT(DISTINCT customer_id) AS retained_customers
    FROM cohort_retention_base
    GROUP BY 1, 2
)

SELECT
    cohort_month,
    months_since_first_purchase,
    retained_customers,
    FIRST_VALUE(retained_customers) OVER (
        PARTITION BY cohort_month
        ORDER BY months_since_first_purchase
    ) AS cohort_size,
    ROUND(
        100.0 * retained_customers
        / NULLIF(
            FIRST_VALUE(retained_customers) OVER (
                PARTITION BY cohort_month
                ORDER BY months_since_first_purchase
            ), 0
        ),
        2
    ) AS retention_rate_pct,
    LAG(retention_rate_pct_placeholder.retention_rate_pct) OVER (
        PARTITION BY cohort_month
        ORDER BY months_since_first_purchase
    ) AS prev_period_retention_rate_pct,
    ROUND(
        retention_rate_pct_placeholder.retention_rate_pct
        - LAG(retention_rate_pct_placeholder.retention_rate_pct) OVER (
            PARTITION BY cohort_month
            ORDER BY months_since_first_purchase
        ),
        2
    ) AS retention_rate_change_pct_points
FROM (
    SELECT
        cohort_month,
        months_since_first_purchase,
        retained_customers,
        ROUND(
            100.0 * retained_customers
            / NULLIF(
                FIRST_VALUE(retained_customers) OVER (
                    PARTITION BY cohort_month
                    ORDER BY months_since_first_purchase
                ), 0
            ),
            2
        ) AS retention_rate_pct
    FROM cohort_counts
) AS retention_rate_pct_placeholder
ORDER BY cohort_month, months_since_first_purchase;