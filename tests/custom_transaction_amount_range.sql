-- Validates that transaction amounts are within a plausible range.
-- Negative or excessively large amounts indicate upstream data issues.
SELECT *
FROM {{ ref('si_transactions_fact') }}
WHERE transaction_amount < 0 OR transaction_amount > {{ var('max_valid_transaction_amount') }}
