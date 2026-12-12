WITH renewal_cohort AS (
    SELECT
        customer_id,
        renewed
    FROM subscription_data.project_data.ol_subscriptions
    WHERE product = 'Healthy Meals'
      AND '2023-01-01' >= subscription_start_date
      AND '2023-01-01' <  subscription_end_date
      AND YEAR(subscription_end_date) = 2023
),

activity_joined AS (
    SELECT
        rc.customer_id,
        rc.renewed,
        a.activity_date,
        a.num_sessions,
        a.total_session_length
    FROM renewal_cohort rc
    LEFT JOIN subscription_data.project_data.ol_customer_activity a
        ON rc.customer_id = a.customer_id
       AND a.product = 'Healthy Meals'
),

activity_agg AS (
    SELECT
        customer_id,
        renewed,
        SUM(CASE WHEN YEAR(activity_date) = 2022 THEN num_sessions ELSE 0 END)          AS total_num_sessions,
        SUM(CASE WHEN YEAR(activity_date) = 2022 THEN total_session_length ELSE 0 END)  AS gross_session_length,
        COUNT(CASE WHEN YEAR(activity_date) = 2022 THEN 1 END)                          AS active_days,
        COUNT(DISTINCT CASE WHEN YEAR(activity_date) = 2022
                             THEN DATE_TRUNC('quarter', activity_date) END)             AS active_quarters
    FROM activity_joined
    GROUP BY customer_id, renewed
)

SELECT
    aa.customer_id,
    aa.renewed,
    aa.total_num_sessions,
    aa.gross_session_length,
    aa.active_days,
    aa.active_quarters,
    CASE WHEN NULLIF(aa.active_quarters, 0) IS NULL THEN 0
         ELSE aa.total_num_sessions / aa.active_quarters
    END AS avg_sessions_per_active_quarter,
    d.age,
    d.education,
    d.income_level,
    d.device_type,
    d.tech_comfort_score
FROM activity_agg aa
LEFT JOIN subscription_data.project_data.ol_customer_demog d
    ON aa.customer_id = d.customer_id
ORDER BY aa.customer_id;
