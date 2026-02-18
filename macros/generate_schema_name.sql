{% macro generate_schema_name(custom_schema_name, node) -%}
    {#
        Routes models to layer-specific schemas based on the custom_schema config.
        Bronze models → BRONZE schema
        Silver models → SILVER schema
        Gold models   → GOLD schema

        Falls back to the target schema if no custom_schema is specified.
    #}
    {%- set default_schema = target.schema -%}

    {%- if custom_schema_name is none -%}
        {{ default_schema }}
    {%- else -%}
        {{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}
