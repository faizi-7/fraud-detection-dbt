/*
    Fraud Trend Analysis
    ====================
    Analyzes fraud patterns over time to identify seasonal trends,
    day-of-week effects, and high-risk time windows. Useful for
    capacity planning and rule threshold tuning.
*/

WITH daily_fraud AS (

    SELECT
        transaction_date::DATE AS analysis_date,
        EXTRACT(DAYOFWEEK FROM transaction_date) AS day_of_week,
        EXTRACT(MONTH FROM transaction_date) AS month_num,
        COUNT(*) AS total_transactions,
        SUM(CASE WHEN is_fraud = 1 THEN 1 ELSE 0 END) AS fraud_count,
        ROUND(
            SUM(CASE WHEN is_fraud = 1 THEN 1 ELSE 0 END)::FLOAT
            / NULLIF(COUNT(*), 0), 4
        ) AS fraud_rate,
        SUM(CASE WHEN is_fraud = 1 THEN transaction_amount ELSE 0 END) AS fraud_loss
    FROM {{ ref('si_transactions_fact') }}
    GROUP BY 1, 2, 3

),

weekly_summary AS (

    SELECT
        day_of_week,
        CASE day_of_week
            WHEN 0 THEN 'Sunday'
            WHEN 1 THEN 'Monday'
            WHEN 2 THEN 'Tuesday'
            WHEN 3 THEN 'Wednesday'
            WHEN 4 THEN 'Thursday'
            WHEN 5 THEN 'Friday'
            WHEN 6 THEN 'Saturday'
        END AS day_name,
        AVG(fraud_rate) AS avg_fraud_rate,
        AVG(fraud_count) AS avg_daily_fraud_count,
        SUM(fraud_loss) AS total_fraud_loss
    FROM daily_fraud
    GROUP BY 1, 2
    ORDER BY avg_fraud_rate DESC

)

SELECT * FROM weekly_summary
