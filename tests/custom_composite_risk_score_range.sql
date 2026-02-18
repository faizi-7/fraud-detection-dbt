-- Validates that composite risk scores are within the 0–100 range.
SELECT *
FROM {{ ref('go_real_time_fraud_detection') }}
WHERE composite_risk_score < 0 OR composite_risk_score > 100
