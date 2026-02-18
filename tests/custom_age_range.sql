-- Validates that user age falls within a reasonable range.
-- Rows returned by this query indicate data quality issues.
SELECT *
FROM {{ ref('si_users_dimension') }}
WHERE age < 13 OR age > 120
