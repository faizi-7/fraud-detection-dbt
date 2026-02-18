{{ config(
    materialized='incremental',
    unique_key='merchant_id'
) }}

WITH merchant_stats AS (

    SELECT
        merchant_id,
        COUNT(transaction_id) AS total_transactions,
        SUM(CASE WHEN is_fraud = 1 THEN 1 ELSE 0 END) AS fraud_transactions,
        SUM(transaction_amount) AS total_transaction_amount,
        SUM(CASE WHEN is_fraud = 1 THEN transaction_amount ELSE 0 END) AS fraudulent_amount,
        AVG(anomaly_score) AS avg_anomaly_score,
        MAX(anomaly_score) AS max_anomaly_score,
        COUNT(DISTINCT user_id) AS unique_users,
        COUNT(DISTINCT device_id) AS unique_devices,
        MIN(transaction_date) AS first_transaction_date,
        MAX(transaction_date) AS last_transaction_date,
        MAX(CASE WHEN is_fraud = 1 THEN transaction_date END) AS last_fraud_date
    FROM {{ ref('si_transactions_fact') }}
    GROUP BY merchant_id

),

enriched AS (

    SELECT
        *,

        -- Fraud rate per merchant
        ROUND(
            fraud_transactions::FLOAT / NULLIF(total_transactions, 0), 4
        ) AS fraud_rate,

        -- Days since last fraudulent transaction
        DATEDIFF('day', last_fraud_date, CURRENT_DATE()) AS days_since_last_fraud,

        -- Risk classification using the custom macro
        {{ classify_risk_tier(
            anomaly_score_column='avg_anomaly_score',
            fraud_count_column='fraud_transactions'
        ) }} AS merchant_risk_tier,

        -- High-risk merchant flag (usable for downstream alerting)
        CASE
            WHEN fraud_transactions::FLOAT / NULLIF(total_transactions, 0) > 0.1 THEN TRUE
            WHEN fraud_transactions > 5 THEN TRUE
            ELSE FALSE
        END AS is_high_risk_merchant,

        -- Activity duration
        DATEDIFF('day', first_transaction_date, last_transaction_date) AS active_period_days

    FROM merchant_stats

)

SELECT * FROM enriched
