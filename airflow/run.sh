#!/bin/bash
# Runs one pipeline step in the pipeline's own environment: run.sh <command...>
# dbt gets its Snowflake key from SSM here, so the key never appears in a command or a log.
set -euo pipefail
cd "$PIPELINE_HOME"
source .venv/bin/activate
if [[ "$1" == "dbt" ]]; then
  export DBT_SNOWFLAKE_PRIVATE_KEY="$(python -c \
    'from extract.common import get_secret; print(get_secret("snowflake/airflow-private-key"))')"
fi
exec "$@"
