{%- macro classify_risk_tier(
    anomaly_score_column,
    fraud_count_column=none,
    critical_threshold=0.9,
    high_threshold=0.7,
    moderate_threshold=0.4
) -%}
    {#
        Classifies entities into risk tiers based on anomaly scores
        and optionally fraud history. Used across silver and gold layers
        for consistent risk categorization.

        Risk Tiers:
            CRITICAL → anomaly score >= critical_threshold OR has fraud history
            HIGH     → anomaly score >= high_threshold
            MODERATE → anomaly score >= moderate_threshold
            LOW      → everything else

        Args:
            anomaly_score_column: Column containing the anomaly score (0.0–1.0)
            fraud_count_column:   Optional column with historical fraud count
            critical_threshold:   Score threshold for CRITICAL tier (default: 0.9)
            high_threshold:       Score threshold for HIGH tier (default: 0.7)
            moderate_threshold:   Score threshold for MODERATE tier (default: 0.4)
    #}
    CASE
        {%- if fraud_count_column is not none %}
        WHEN {{ fraud_count_column }} > 0 AND {{ anomaly_score_column }} >= {{ high_threshold }}
            THEN 'CRITICAL'
        {%- endif %}
        WHEN {{ anomaly_score_column }} >= {{ critical_threshold }}
            THEN 'CRITICAL'
        WHEN {{ anomaly_score_column }} >= {{ high_threshold }}
            THEN 'HIGH'
        WHEN {{ anomaly_score_column }} >= {{ moderate_threshold }}
            THEN 'MODERATE'
        ELSE 'LOW'
    END
{%- endmacro %}
