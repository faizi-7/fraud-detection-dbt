-- Validates that fraud rates computed for merchants are between 0 and 1.
-- Any value outside this range indicates a calculation error.
SELECT *
FROM {{ ref('go_merchant_risk_assessment') }}
WHERE fraud_rate < 0 OR fraud_rate > 1
