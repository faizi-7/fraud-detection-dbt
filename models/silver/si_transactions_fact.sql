{{ config(
    materialized='incremental',
    unique_key='transaction_id'
) }}

WITH base_transactions AS (

    SELECT *
    FROM {{ ref('br_fraud_detection_raw_data_historical') }}
    WHERE _dq_missing_required_fields = FALSE
    {% if is_incremental() %}
        AND transaction_id > (SELECT MAX(transaction_id) FROM {{ this }})
    {% endif %}

),

enriched AS (

    SELECT
        transaction_id,
        user_id,
        transaction_date,
        transaction_amount,
        transaction_type,
        merchant_id,
        currency,
        transaction_status,
        device_type,
        ip_address,
        payment_method,
        suspicious_flag,
        is_fraud,
        anomaly_score,
        age,
        gender,
        account_creation_date,
        location,
        location_coordinates,
        account_status,
        device_id,
        user_profile_completeness,
        previous_fraud_attempts,

        -- Temporal features for fraud pattern analysis
        EXTRACT(HOUR FROM transaction_date)      AS transaction_hour,
        EXTRACT(DAYOFWEEK FROM transaction_date)  AS transaction_day_of_week,
        CASE
            WHEN EXTRACT(DAYOFWEEK FROM transaction_date) IN (0, 6) THEN TRUE
            ELSE FALSE
        END AS is_weekend,
        CASE
            WHEN EXTRACT(HOUR FROM transaction_date) BETWEEN 0 AND 5 THEN TRUE
            ELSE FALSE
        END AS is_nighttime,

        -- Transaction amount classification
        CASE
            WHEN transaction_amount < 50 THEN 'MICRO'
            WHEN transaction_amount < 200 THEN 'SMALL'
            WHEN transaction_amount < 1000 THEN 'MEDIUM'
            WHEN transaction_amount < 5000 THEN 'LARGE'
            ELSE 'HIGH_VALUE'
        END AS amount_bucket,

        -- Risk tier using the custom macro
        {{ classify_risk_tier(
            anomaly_score_column='anomaly_score',
            fraud_count_column='previous_fraud_attempts',
            critical_threshold=var('anomaly_score_high'),
            high_threshold=var('anomaly_score_moderate')
        ) }} AS risk_tier,

        -- Transaction velocity (transactions per user in rolling 24h window)
        {{ calculate_velocity_score(
            table_ref='base_transactions',
            partition_column='user_id',
            timestamp_column='transaction_date',
            window_hours=var('velocity_window_hours')
        ) }} AS user_transaction_velocity

    FROM base_transactions

)

SELECT * FROM enriched
