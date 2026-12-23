"""09:00 UTC check: did today's run write a file for every raw table? Email the ones missing.

Runs outside the Airflow server, so it also catches a server that never started.
"""

import json
import os
from datetime import UTC, date, datetime
from pathlib import Path

import boto3

EXPECTED = json.loads((Path(__file__).parent / "expected_files.json").read_text())


def missing_files(s3, bucket: str, day: date, expected: list[str]) -> list[str]:
    """Tables with no file under today's load_date folder. Lists only: never reads a file."""
    missing = []
    for table in expected:
        prefix = f"{table}/load_date={day.isoformat()}/"
        if s3.list_objects_v2(Bucket=bucket, Prefix=prefix, MaxKeys=1)["KeyCount"] == 0:
            missing.append(table)
    return missing


def handler(event, context) -> dict:
    day = datetime.now(UTC).date()
    missing = missing_files(boto3.client("s3"), os.environ["RAW_BUCKET"], day, EXPECTED)
    if missing:
        subject = f"CDEBite raw check: {len(missing)} of {len(EXPECTED)} files missing for {day}"
        boto3.client("sns").publish(
            TopicArn=os.environ["ALERT_TOPIC_ARN"],
            Subject=subject,
            Message="No file today for:\n" + "\n".join(missing),
        )
    return {"day": day.isoformat(), "missing": missing}
