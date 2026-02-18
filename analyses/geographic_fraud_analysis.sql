/*
    Geographic Fraud Pattern Analysis
    ==================================
    Identifies geographic hotspots for fraudulent activity based on
    user location data. Highlights locations with disproportionately
    high fraud rates compared to transaction volume.
*/

WITH location_fraud_stats AS (

    SELECT
        tf.location,
        COUNT(tf.transaction_id) AS total_transactions,
        SUM(CASE WHEN tf.is_fraud = 1 THEN 1 ELSE 0 END) AS fraud_transactions,
        ROUND(
            SUM(CASE WHEN tf.is_fraud = 1 THEN 1 ELSE 0 END)::FLOAT
            / NULLIF(COUNT(tf.transaction_id), 0), 4
        ) AS location_fraud_rate,
        SUM(CASE WHEN tf.is_fraud = 1 THEN tf.transaction_amount ELSE 0 END) AS fraud_loss,
        COUNT(DISTINCT tf.user_id) AS unique_users,
        COUNT(DISTINCT tf.merchant_id) AS unique_merchants,
        AVG(tf.anomaly_score) AS avg_anomaly_score
    FROM {{ ref('si_transactions_fact') }} tf
    WHERE tf.location IS NOT NULL
    GROUP BY tf.location
    HAVING COUNT(tf.transaction_id) >= 10

),

ranked AS (

    SELECT
        *,
        RANK() OVER (ORDER BY location_fraud_rate DESC) AS fraud_rate_rank,
        RANK() OVER (ORDER BY fraud_loss DESC) AS fraud_loss_rank
    FROM location_fraud_stats

)

SELECT *
FROM ranked
WHERE fraud_rate_rank <= 20 OR fraud_loss_rank <= 20
ORDER BY fraud_loss DESC
