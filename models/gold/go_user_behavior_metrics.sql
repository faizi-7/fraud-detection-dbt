{{ config(
    materialized='incremental',
    unique_key='user_id'
) }}

WITH user_transaction_stats AS (

    SELECT
        user_id,
        COUNT(transaction_id) AS total_transactions,
        AVG(transaction_amount) AS avg_transaction_amount,
        STDDEV(transaction_amount) AS stddev_transaction_amount,
        SUM(CASE WHEN is_fraud = 1 THEN 1 ELSE 0 END) AS fraud_transactions,
        COUNT(DISTINCT device_id) AS unique_devices_used,
        COUNT(DISTINCT merchant_id) AS unique_merchants,
        MAX(transaction_date) AS last_transaction_date,
        MIN(transaction_date) AS first_transaction_date,

        -- Preferred payment method (most used)
        MODE(payment_method) AS preferred_payment_method,

        -- Temporal patterns
        AVG(CASE WHEN is_weekend THEN 1 ELSE 0 END) AS weekend_transaction_ratio,
        AVG(CASE WHEN is_nighttime THEN 1 ELSE 0 END) AS nighttime_transaction_ratio

    FROM {{ ref('si_transactions_fact') }}
    GROUP BY user_id

),

enriched AS (

    SELECT
        *,

        -- Fraud rate per user
        ROUND(
            fraud_transactions::FLOAT / NULLIF(total_transactions, 0), 4
        ) AS user_fraud_rate,

        -- Activity span in days
        DATEDIFF('day', first_transaction_date, last_transaction_date) AS activity_span_days,

        -- Average daily transaction frequency
        ROUND(
            total_transactions::FLOAT
            / NULLIF(DATEDIFF('day', first_transaction_date, last_transaction_date), 0), 2
        ) AS avg_daily_transactions,

        -- Behavioral risk segment
        CASE
            WHEN fraud_transactions::FLOAT / NULLIF(total_transactions, 0) > 0.15 THEN 'FRAUDSTER'
            WHEN unique_devices_used > 5
                 AND nighttime_transaction_ratio > 0.5 THEN 'SUSPICIOUS_PATTERN'
            WHEN fraud_transactions > 0 THEN 'AT_RISK'
            WHEN total_transactions > 100 THEN 'POWER_USER'
            ELSE 'NORMAL'
        END AS behavioral_segment

    FROM user_transaction_stats

)

SELECT * FROM enriched
