WITH row_arr AS (
    SELECT
        customer_id,
        product,
        subscription_start_date,
        subscription_end_date,
        CASE WHEN DATEDIFF(DAY, subscription_start_date, subscription_end_date) <> 0
             THEN subscription_amount * 365 / DATEDIFF(DAY, subscription_start_date, subscription_end_date)
             ELSE 0 END AS row_arr
    FROM subscription_data.project_data.ol_subscriptions
    WHERE product = 'Healthy Meals'
),

snapshot AS (
    SELECT
        customer_id,
        snap_date,
        SUM(row_arr) AS arr
    FROM row_arr
    INNER JOIN (
        SELECT * FROM (VALUES (DATE '2023-12-01'), (DATE '2024-12-01')) AS s(snap_date)
    ) snaps
        ON subscription_start_date <= snap_date
       AND subscription_end_date   >  snap_date
    GROUP BY customer_id, snap_date
),

customer_arr AS (
    SELECT
        customer_id,
        SUM(CASE WHEN snap_date = '2023-12-01' THEN arr END) AS arr_dec23,
        SUM(CASE WHEN snap_date = '2024-12-01' THEN arr END) AS arr_dec24
    FROM snapshot
    GROUP BY customer_id
)

SELECT
    customer_id,
    COALESCE(arr_dec23, 0) AS arr_dec23,
    COALESCE(arr_dec24, 0) AS arr_dec24,
    LEAST(COALESCE(arr_dec24, 0), COALESCE(arr_dec23, 0)) AS retained_arr
FROM customer_arr
WHERE arr_dec23 > 0;
