{# Raw timestamps arrive as TIMESTAMP_LTZ. Staging stores them as UTC without a time zone. #}
{% macro to_utc(column) -%}
    convert_timezone('UTC', {{ column }})::timestamp_ntz
{%- endmacro %}
