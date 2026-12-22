# Airflow image for the CDEBite pipeline. Built and pushed by CD, one tag per commit.
# Airflow only orders the work. The pipeline code and dbt run in their own virtual
# environment, so their versions never clash with Airflow's.
FROM apache/airflow:3.4.1-python3.12

ENV PIPELINE_HOME=/opt/airflow/pipeline
COPY --chown=airflow:root requirements.txt /tmp/requirements.txt
RUN python -m venv "$PIPELINE_HOME/.venv" \
    && "$PIPELINE_HOME/.venv/bin/pip" install --no-cache-dir -r /tmp/requirements.txt

COPY --chown=airflow:root extract "$PIPELINE_HOME/extract"
COPY --chown=airflow:root load "$PIPELINE_HOME/load"
COPY --chown=airflow:root transform "$PIPELINE_HOME/transform"
COPY --chown=airflow:root airflow/run.sh "$PIPELINE_HOME/run.sh"
COPY --chown=airflow:root airflow/dags /opt/airflow/dags

# dbt writes its compiled files and logs here, not into the code folder.
ENV DBT_TARGET_PATH=/tmp/dbt/target \
    DBT_LOG_PATH=/tmp/dbt/logs \
    DBT_PROFILES_DIR="$PIPELINE_HOME/transform"
