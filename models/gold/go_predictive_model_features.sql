{{ config(
    materialized='incremental',
    unique_key='transaction_id'
) }}

WITH transactions AS (

    SELECT * FROM {{ ref('si_transactions_fact') }}

),

user_metrics AS (

    SELECT * FROM {{ ref('go_user_behavior_metrics') }}

),

merchant_risk AS (

    SELECT * FROM {{ ref('go_merchant_risk_assessment') }}

),

device_info AS (

    SELECT * FROM {{ ref('si_devices_dimension') }}

),

features AS (

    SELECT
        t.transaction_id,
        t.transaction_amount,
        t.transaction_type,
        t.anomaly_score,
        t.risk_tier,
        t.user_transaction_velocity,
        t.transaction_hour,
        t.is_weekend,
        t.is_nighttime,

        -- User behavioral features
        um.total_transactions AS user_total_transactions,
        um.avg_transaction_amount AS user_avg_transaction_amount,
        um.stddev_transaction_amount AS user_stddev_amount,
        um.fraud_transactions AS user_fraud_count,
        um.user_fraud_rate,
        um.unique_devices_used AS user_unique_devices,
        um.behavioral_segment AS user_behavioral_segment,

        -- Transaction deviation from user average
        ROUND(
            t.transaction_amount / NULLIF(um.avg_transaction_amount, 0), 4
        ) AS amount_to_user_avg_ratio,

        -- Z-score of transaction amount relative to user history
        CASE
            WHEN um.stddev_transaction_amount > 0
            THEN ROUND(
                (t.transaction_amount - um.avg_transaction_amount)
                / um.stddev_transaction_amount, 4
            )
            ELSE 0
        END AS amount_zscore,

        -- Merchant risk features
        mr.fraud_rate AS merchant_fraud_rate,
        mr.avg_anomaly_score AS merchant_avg_anomaly_score,
        mr.merchant_risk_tier,
        mr.is_high_risk_merchant,

        -- Device risk features
        di.is_shared_device,
        di.device_fraud_rate,
        di.distinct_users_on_device,

        -- Target variable
        t.is_fraud

    FROM transactions t
    LEFT JOIN user_metrics um ON t.user_id = um.user_id
    LEFT JOIN merchant_risk mr ON t.merchant_id = mr.merchant_id
    LEFT JOIN device_info di ON t.device_id = di.device_id
    {% if is_incremental() %}
        WHERE t.transaction_id > (SELECT MAX(transaction_id) FROM {{ this }})
    {% endif %}

)

SELECT * FROM features
