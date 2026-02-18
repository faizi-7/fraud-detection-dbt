{{ config(
    materialized='incremental',
    unique_key='device_id'
) }}

WITH device_base AS (

    SELECT
        device_id,
        FIRST_VALUE(device_type) OVER (
            PARTITION BY device_id ORDER BY transaction_date DESC
        ) AS device_type,
        FIRST_VALUE(ip_address) OVER (
            PARTITION BY device_id ORDER BY transaction_date DESC
        ) AS ip_address
    FROM {{ ref('br_fraud_detection_raw_data_historical') }}
    {% if is_incremental() %}
        WHERE device_id > (SELECT MAX(device_id) FROM {{ this }})
    {% endif %}

),

device_stats AS (

    SELECT
        device_id,
        COUNT(*)              AS total_transactions_on_device,
        COUNT(DISTINCT user_id) AS distinct_users_on_device,
        SUM(is_fraud)          AS fraud_count_on_device
    FROM {{ ref('br_fraud_detection_raw_data_historical') }}
    GROUP BY device_id

),

deduplicated_base AS (

    SELECT DISTINCT * FROM device_base

),

enriched AS (

    SELECT
        db.device_id,
        db.device_type,
        db.ip_address,
        ds.total_transactions_on_device,
        ds.distinct_users_on_device,
        ds.fraud_count_on_device,

        -- Shared device detection (multiple users on same device = risk signal)
        CASE
            WHEN ds.distinct_users_on_device > 1 THEN TRUE
            ELSE FALSE
        END AS is_shared_device,

        -- Device fraud rate
        CASE
            WHEN ds.total_transactions_on_device > 0
            THEN ROUND(ds.fraud_count_on_device::FLOAT / ds.total_transactions_on_device, 4)
            ELSE 0
        END AS device_fraud_rate

    FROM deduplicated_base db
    LEFT JOIN device_stats ds ON db.device_id = ds.device_id

)

SELECT * FROM enriched
