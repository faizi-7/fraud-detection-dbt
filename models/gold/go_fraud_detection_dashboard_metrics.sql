{{ config(
    materialized='table',
    unique_key='metric_date'
) }}

WITH daily_metrics AS (

    SELECT
        transaction_date::DATE AS metric_date,
        COUNT(transaction_id) AS total_transactions,
        SUM(CASE WHEN is_fraud = 1 THEN 1 ELSE 0 END) AS fraud_transactions,
        SUM(transaction_amount) AS total_amount,
        SUM(CASE WHEN is_fraud = 1 THEN transaction_amount ELSE 0 END) AS fraudulent_amount,
        COUNT(DISTINCT user_id) AS active_users,
        COUNT(DISTINCT merchant_id) AS active_merchants,
        AVG(anomaly_score) AS avg_anomaly_score,

        -- Fraud rate for the day
        ROUND(
            SUM(CASE WHEN is_fraud = 1 THEN 1 ELSE 0 END)::FLOAT
            / NULLIF(COUNT(transaction_id), 0), 4
        ) AS daily_fraud_rate,

        -- Average transaction amount for fraud vs legitimate
        AVG(CASE WHEN is_fraud = 1 THEN transaction_amount END) AS avg_fraud_amount,
        AVG(CASE WHEN is_fraud = 0 THEN transaction_amount END) AS avg_legit_amount,

        -- Risk tier distribution
        SUM(CASE WHEN risk_tier = 'CRITICAL' THEN 1 ELSE 0 END) AS critical_risk_count,
        SUM(CASE WHEN risk_tier = 'HIGH' THEN 1 ELSE 0 END) AS high_risk_count,
        SUM(CASE WHEN risk_tier = 'MODERATE' THEN 1 ELSE 0 END) AS moderate_risk_count,
        SUM(CASE WHEN risk_tier = 'LOW' THEN 1 ELSE 0 END) AS low_risk_count

    FROM {{ ref('si_transactions_fact') }}
    GROUP BY transaction_date::DATE

),

with_trends AS (

    SELECT
        *,

        -- 7-day rolling averages for trend detection
        AVG(fraud_transactions) OVER (
            ORDER BY metric_date ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ) AS fraud_7d_moving_avg,

        AVG(total_transactions) OVER (
            ORDER BY metric_date ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ) AS transactions_7d_moving_avg,

        -- Day-over-day fraud change
        fraud_transactions - LAG(fraud_transactions, 1) OVER (
            ORDER BY metric_date
        ) AS fraud_count_change_dod,

        -- Trend indicator
        CASE
            WHEN fraud_transactions > AVG(fraud_transactions) OVER (
                ORDER BY metric_date ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
            ) * 1.5 THEN 'SPIKE'
            WHEN fraud_transactions > AVG(fraud_transactions) OVER (
                ORDER BY metric_date ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
            ) THEN 'ABOVE_AVG'
            ELSE 'NORMAL'
        END AS fraud_trend_indicator

    FROM daily_metrics

)

SELECT * FROM with_trends
ORDER BY metric_date DESC
