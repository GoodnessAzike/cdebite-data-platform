"""Daily CDEBite pipeline: extract the sources, load Snowflake, build dbt, stop the server.

Each run covers its data interval [start, end). A rerun reads the same window and replaces
the same day, so it gives the same rows.
"""

import os
from datetime import datetime, timedelta

import boto3
import requests
from airflow.providers.standard.operators.bash import BashOperator
from airflow.sdk import dag, task
from airflow.timetables.interval import CronDataIntervalTimetable

RUN = "/opt/airflow/pipeline/run.sh"
WINDOW = "--start {{ data_interval_start.isoformat() }} --end {{ data_interval_end.isoformat() }}"
LOAD_DATE = "--load-date {{ data_interval_end.strftime('%Y-%m-%d') }}"
IMDS = "http://169.254.169.254/latest"


def alert(context) -> None:
    """Email the failure through SNS: which task, which run, which try, and the error."""
    ti = context["task_instance"]
    body = (
        f"DAG: {ti.dag_id}\n"
        f"Task: {ti.task_id}\n"
        f"Run: {context['run_id']}\n"
        f"Try: {ti.try_number}\n"
        f"Error: {context.get('exception')}\n"
    )
    boto3.client("sns").publish(
        TopicArn=os.environ["ALERT_TOPIC_ARN"],
        Subject=f"CDEBite pipeline failed: {ti.task_id}"[:100],
        Message=body,
    )


@dag(
    schedule=CronDataIntervalTimetable("15 6 * * *", timezone="UTC"),
    start_date=datetime(2026, 12, 1),
    catchup=False,
    max_active_runs=1,
    # A replaced server starts with an empty database; the DAG must run without a manual unpause.
    is_paused_upon_creation=False,
    default_args={
        "retries": 1,
        "retry_delay": timedelta(minutes=5),
        "on_failure_callback": alert,
    },
    tags=["cdebite"],
)
def cdebite_daily():
    sheets = BashOperator(
        task_id="extract_sheets", bash_command=f"{RUN} python -m extract.sheets {LOAD_DATE}"
    )
    supabase = BashOperator(
        task_id="extract_supabase", bash_command=f"{RUN} python -m extract.supabase {WINDOW}"
    )
    events = BashOperator(
        task_id="extract_s3_events", bash_command=f"{RUN} python -m extract.s3_events {WINDOW}"
    )
    load = BashOperator(
        task_id="load_snowflake", bash_command=f"{RUN} python -m load.snowflake {LOAD_DATE}"
    )
    build = BashOperator(
        task_id="dbt_build", bash_command=f"{RUN} dbt build --project-dir transform"
    )

    @task
    def stop_server() -> None:
        """Stop this server whether the run passed or failed: an idle server only costs money."""
        token = requests.put(
            f"{IMDS}/api/token",
            headers={"X-aws-ec2-metadata-token-ttl-seconds": "60"},
            timeout=2,
        ).text
        instance_id = requests.get(
            f"{IMDS}/meta-data/instance-id",
            headers={"X-aws-ec2-metadata-token": token},
            timeout=2,
        ).text
        boto3.client("ec2").stop_instances(InstanceIds=[instance_id])

    # A teardown runs after the others whatever happened, and doesn't decide the run's state:
    # a failed dbt build still shows the run as failed.
    [sheets, supabase, events] >> load >> build >> stop_server().as_teardown()


cdebite_daily()
