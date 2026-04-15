WITH monthly_revenue AS (
    SELECT
        user_id,
        game_name,
        DATE_TRUNC('month', payment_date)::DATE AS payment_month,
        SUM(revenue_amount_usd) AS total_revenue
    FROM project.games_payments
    GROUP BY 1,2,3
),

user_windows AS (
    SELECT
        user_id,
        game_name,
        payment_month,
        total_revenue,

        -- попередній платіж
        LAG(payment_month) OVER (
            PARTITION BY user_id, game_name
            ORDER BY payment_month
        ) AS previous_paid_month,

        -- попередній календарний місяць
        (payment_month - INTERVAL '1 month')::DATE AS previous_calendar_month,

        -- revenue попереднього платежу
        LAG(total_revenue) OVER (
            PARTITION BY user_id, game_name
            ORDER BY payment_month
        ) AS previous_paid_month_revenue,

        -- наступний календарний місяць
        (payment_month + INTERVAL '1 month')::DATE AS next_calendar_month,

        -- наступний платіж
        LEAD(payment_month) OVER (
            PARTITION BY user_id, game_name
            ORDER BY payment_month
        ) AS next_paid_month

    FROM monthly_revenue
),

final_metrics AS (
    SELECT
        *,

        -- NEW MRR
        CASE 
            WHEN previous_paid_month IS NULL 
            THEN total_revenue
        END AS new_mrr,

        -- NEW USERS
        CASE 
            WHEN previous_paid_month IS NULL 
            THEN 1
        END AS new_paid_users,

        -- EXPANSION
        CASE 
            WHEN previous_paid_month = previous_calendar_month
             AND total_revenue > previous_paid_month_revenue
            THEN total_revenue - previous_paid_month_revenue
        END AS expansion_mrr,

        -- CONTRACTION
        CASE 
            WHEN previous_paid_month = previous_calendar_month
             AND total_revenue < previous_paid_month_revenue
            THEN total_revenue - previous_paid_month_revenue
        END AS contraction_mrr,

        -- CHURNED REVENUE
        CASE 
            WHEN next_paid_month IS NULL 
              OR next_paid_month != next_calendar_month
            THEN total_revenue
        END AS churned_revenue,

        -- CHURNED USERS
        CASE 
            WHEN next_paid_month IS NULL 
              OR next_paid_month != next_calendar_month
            THEN 1
        END AS churned_users

    FROM user_windows
)

SELECT
    fm.*,
    u.language,
    u.has_older_device_model,
    u.age
FROM final_metrics fm
LEFT JOIN project.games_paid_users u
    ON fm.user_id = u.user_id
   AND fm.game_name = u.game_name
ORDER BY fm.user_id, fm.game_name, fm.payment_month;

 SELECT
        Count(DISTINCT user_id) AS paid_users,
        DATE_TRUNC('month', payment_date)::DATE AS payment_month
        --        SUM(revenue_amount_usd) AS total_revenue
        
    FROM project.games_payments
    GROUP BY 2
    ORDER BY 2
