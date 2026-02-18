{{ config(
    materialized='incremental',
    unique_key='transaction_id'
) }}

WITH flagged_transactions AS (

    SELECT
        tf.transaction_id,
        tf.transaction_date,
        tf.transaction_amount,
        tf.transaction_type,
        tf.user_id,
        tf.merchant_id,
        tf.device_id,
        tf.ip_address,
        tf.anomaly_score,
        tf.is_fraud,
        tf.risk_tier,
        tf.user_transaction_velocity,
        tf.is_weekend,
        tf.is_nighttime,
        tf.amount_bucket,

        -- User context signals
        ud.risk_segment AS user_risk_segment,
        ud.is_high_risk AS user_is_high_risk,
        ud.previous_fraud_attempts,
        ud.account_age_days,

        -- Device context signals
        dd.is_shared_device,
        dd.device_fraud_rate,
        dd.distinct_users_on_device

    FROM {{ ref('si_transactions_fact') }} tf
    LEFT JOIN {{ ref('si_users_dimension') }} ud ON tf.user_id = ud.user_id
    LEFT JOIN {{ ref('si_devices_dimension') }} dd ON tf.device_id = dd.device_id
    WHERE tf.anomaly_score > {{ var('anomaly_score_moderate') }} OR tf.is_fraud = 1
    {% if is_incremental() %}
        AND tf.transaction_id > (SELECT MAX(transaction_id) FROM {{ this }})
    {% endif %}

),

scored AS (

    SELECT
        *,

        -- Composite risk score: weighted combination of signals (0–100 scale)
        ROUND(
            (anomaly_score * 30)
            + (CASE WHEN user_is_high_risk THEN 20 ELSE 0 END)
            + (CASE WHEN is_shared_device THEN 15 ELSE 0 END)
            + (CASE WHEN is_nighttime THEN 10 ELSE 0 END)
            + (CASE WHEN user_transaction_velocity > 5 THEN 15 ELSE 0 END)
            + (CASE WHEN device_fraud_rate > 0.1 THEN 10 ELSE 0 END)
        , 2) AS composite_risk_score,

        -- Fraud risk level using the composite score
        CASE
            WHEN (anomaly_score * 30)
                 + (CASE WHEN user_is_high_risk THEN 20 ELSE 0 END)
                 + (CASE WHEN is_shared_device THEN 15 ELSE 0 END)
                 + (CASE WHEN is_nighttime THEN 10 ELSE 0 END)
                 + (CASE WHEN user_transaction_velocity > 5 THEN 15 ELSE 0 END)
                 + (CASE WHEN device_fraud_rate > 0.1 THEN 10 ELSE 0 END) >= 70
            THEN 'BLOCK'
            WHEN (anomaly_score * 30)
                 + (CASE WHEN user_is_high_risk THEN 20 ELSE 0 END)
                 + (CASE WHEN is_shared_device THEN 15 ELSE 0 END)
                 + (CASE WHEN is_nighttime THEN 10 ELSE 0 END)
                 + (CASE WHEN user_transaction_velocity > 5 THEN 15 ELSE 0 END)
                 + (CASE WHEN device_fraud_rate > 0.1 THEN 10 ELSE 0 END) >= 45
            THEN 'REVIEW'
            ELSE 'MONITOR'
        END AS recommended_action

    FROM flagged_transactions

)

SELECT * FROM scored
