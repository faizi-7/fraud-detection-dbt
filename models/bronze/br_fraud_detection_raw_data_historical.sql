{{ config(
    materialized='incremental',
    unique_key='transaction_id'
) }}

WITH raw_data AS (

    SELECT
        TransactionID::STRING      AS transaction_id,
        UserID::STRING             AS user_id,
        TransactionDate::TIMESTAMP AS transaction_date,
        TransactionAmount::FLOAT   AS transaction_amount,
        TransactionType::STRING    AS transaction_type,
        MerchantID::STRING         AS merchant_id,
        Currency::STRING           AS currency,
        TransactionStatus::STRING  AS transaction_status,
        DeviceType::STRING         AS device_type,
        IP_Address::STRING         AS ip_address,
        PaymentMethod::STRING      AS payment_method,
        LocationCoordinates::STRING AS location_coordinates,
        CAST(SuspiciousFlag AS INT) AS suspicious_flag,
        CAST(IsFraud AS INT)       AS is_fraud,
        ReviewStatus::STRING       AS review_status,
        AnomalyScore::FLOAT        AS anomaly_score,
        TransactionTime::STRING    AS transaction_time,
        Age::INT                   AS age,
        Gender::STRING             AS gender,
        AccountCreationDate::TIMESTAMP AS account_creation_date,
        Location::STRING           AS location,
        AccountStatus::STRING      AS account_status,
        DeviceID::STRING           AS device_id,
        UserProfileCompleteness::FLOAT AS user_profile_completeness,
        PreviousFraudAttempts::INT AS previous_fraud_attempts
    FROM {{ source('fraud_detection', 'transactions_staging') }}
    {% if is_incremental() %}
        WHERE TransactionID::STRING > (SELECT MAX(transaction_id) FROM {{ this }})
    {% endif %}

),

validated AS (

    SELECT
        *,

        -- Data quality flags for downstream monitoring
        CASE
            WHEN transaction_amount IS NULL OR transaction_amount < 0 THEN TRUE
            WHEN transaction_amount > {{ var('max_valid_transaction_amount') }} THEN TRUE
            ELSE FALSE
        END AS _dq_invalid_amount,

        CASE
            WHEN age IS NULL THEN TRUE
            WHEN age < {{ var('min_valid_age') }} OR age > {{ var('max_valid_age') }} THEN TRUE
            ELSE FALSE
        END AS _dq_invalid_age,

        CASE
            WHEN anomaly_score IS NULL THEN TRUE
            WHEN anomaly_score < 0.0 OR anomaly_score > 1.0 THEN TRUE
            ELSE FALSE
        END AS _dq_invalid_anomaly_score,

        CASE
            WHEN transaction_id IS NULL OR user_id IS NULL OR merchant_id IS NULL THEN TRUE
            ELSE FALSE
        END AS _dq_missing_required_fields,

        CURRENT_TIMESTAMP() AS _loaded_at

    FROM raw_data

)

SELECT DISTINCT * FROM validated
