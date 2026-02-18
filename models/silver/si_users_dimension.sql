{{ config(
    materialized='incremental',
    unique_key='user_id'
) }}

WITH latest_user_data AS (

    SELECT
        user_id,
        FIRST_VALUE(age) OVER (
            PARTITION BY user_id ORDER BY transaction_date DESC
        ) AS age,
        FIRST_VALUE(gender) OVER (
            PARTITION BY user_id ORDER BY transaction_date DESC
        ) AS gender,
        FIRST_VALUE(account_creation_date) OVER (
            PARTITION BY user_id ORDER BY transaction_date DESC
        ) AS account_creation_date,
        FIRST_VALUE(account_status) OVER (
            PARTITION BY user_id ORDER BY transaction_date DESC
        ) AS account_status,
        FIRST_VALUE(user_profile_completeness) OVER (
            PARTITION BY user_id ORDER BY transaction_date DESC
        ) AS user_profile_completeness,
        FIRST_VALUE(previous_fraud_attempts) OVER (
            PARTITION BY user_id ORDER BY transaction_date DESC
        ) AS previous_fraud_attempts,
        FIRST_VALUE(location) OVER (
            PARTITION BY user_id ORDER BY transaction_date DESC
        ) AS user_location
    FROM {{ ref('br_fraud_detection_raw_data_historical') }}
    {% if is_incremental() %}
        WHERE user_id > (SELECT MAX(user_id) FROM {{ this }})
    {% endif %}

),

deduplicated AS (

    SELECT DISTINCT * FROM latest_user_data

),

enriched AS (

    SELECT
        user_id,
        age,
        gender,
        account_creation_date,
        account_status,
        user_profile_completeness,
        previous_fraud_attempts,
        user_location,

        -- Account maturity
        DATEDIFF('day', account_creation_date, CURRENT_DATE()) AS account_age_days,

        -- Age segmentation for demographic analysis
        CASE
            WHEN age < 25 THEN '18-24'
            WHEN age < 35 THEN '25-34'
            WHEN age < 45 THEN '35-44'
            WHEN age < 55 THEN '45-54'
            WHEN age < 65 THEN '55-64'
            ELSE '65+'
        END AS age_bracket,

        -- User risk assessment based on profile and history
        CASE
            WHEN previous_fraud_attempts > 2 THEN 'HIGH_RISK'
            WHEN previous_fraud_attempts > 0 AND user_profile_completeness < 0.5 THEN 'HIGH_RISK'
            WHEN previous_fraud_attempts > 0 THEN 'ELEVATED_RISK'
            WHEN user_profile_completeness < 0.3 THEN 'ELEVATED_RISK'
            ELSE 'STANDARD'
        END AS risk_segment,

        -- High-risk flag for quick filtering
        CASE
            WHEN previous_fraud_attempts > 0 OR account_status = 'Suspended' THEN TRUE
            ELSE FALSE
        END AS is_high_risk

    FROM deduplicated

)

SELECT * FROM enriched
