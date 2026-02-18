-- Validates that risk tier values are within the expected set.
-- Unexpected values indicate a macro logic error.
SELECT *
FROM {{ ref('si_transactions_fact') }}
WHERE risk_tier NOT IN ('CRITICAL', 'HIGH', 'MODERATE', 'LOW')
