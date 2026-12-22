{# IDs typed by hand in the Sheets can have a leading # and capitals: #C2C37A5D-... #}
{% macro clean_id(column) -%}
    lower(trim(replace({{ column }}, '#', '')))
{%- endmacro %}
