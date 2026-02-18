{%- macro calculate_velocity_score(
    table_ref,
    partition_column,
    timestamp_column,
    window_hours=24
) -%}
    {#
        Calculates a transaction velocity score for fraud detection.
        Velocity = number of transactions within a rolling time window per entity.

        High velocity indicates potential automated fraud or account takeover.

        Args:
            table_ref:        CTE or table alias to reference
            partition_column: Entity to partition by (e.g., UserID, DeviceID, MerchantID)
            timestamp_column: Timestamp column for the rolling window
            window_hours:     Size of the lookback window in hours (default: 24)
    #}
    COUNT(*) OVER (
        PARTITION BY {{ partition_column }}
        ORDER BY {{ timestamp_column }}
        RANGE BETWEEN INTERVAL '{{ window_hours }} HOURS' PRECEDING AND CURRENT ROW
    )
{%- endmacro %}
