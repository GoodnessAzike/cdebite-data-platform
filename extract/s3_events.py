"""S3 events: app events and courier GPS pings from CDE's bucket.

Files sit in one folder per day, but a late event can land in an older folder. Each run reads
the last few day folders and keeps the rows that arrived inside the run's window.
"""

import argparse
import io
import itertools
import json
import logging
from collections.abc import Iterator
from datetime import datetime, timedelta

import boto3
import pyarrow as pa
import pyarrow.compute as pc
import pyarrow.parquet as pq

from extract.common import get_secret, write_raw_batches

SOURCE = "s3_events"
SOURCE_BUCKET = "cde-capstone-project"
LOOKBACK_DAYS = 3

# Dataset -> the column that says when each row arrived.
DATASETS = {"app_events": "ingested_at", "driver_gps_pings": "received_at"}

log = logging.getLogger(__name__)


def day_prefixes(dataset: str, start: datetime, end: datetime) -> list[str]:
    first = start.date() - timedelta(days=LOOKBACK_DAYS)
    days = (end.date() - first).days + 1
    return [
        f"cdebite/{dataset}/" + (first + timedelta(days=n)).strftime("year=%Y/month=%m/day=%d/")
        for n in range(days)
    ]


def in_window(data: pa.Table, column: str, start: datetime, end: datetime) -> pa.Table:
    arrived = data[column]
    bound = data.schema.field(column).type
    keep = pc.and_(
        pc.greater_equal(arrived, pa.scalar(start, bound)),
        pc.less(arrived, pa.scalar(end, bound)),
    )
    return data.filter(keep)


def source_client():
    """CDE's bucket is read with CDE's read-only keys, kept in SSM."""
    keys = json.loads(get_secret("cde/aws-read-keys"))
    return boto3.client(
        "s3",
        region_name="eu-central-1",
        aws_access_key_id=keys["aws_access_key_id"],
        aws_secret_access_key=keys["aws_secret_access_key"],
    )


def read_window(s3, dataset: str, start: datetime, end: datetime) -> Iterator[pa.Table]:
    column = DATASETS[dataset]
    for prefix in day_prefixes(dataset, start, end):
        listing = s3.list_objects_v2(Bucket=SOURCE_BUCKET, Prefix=prefix)
        for item in listing.get("Contents", []):
            body = s3.get_object(Bucket=SOURCE_BUCKET, Key=item["Key"])["Body"].read()
            yield in_window(pq.read_table(io.BytesIO(body)), column, start, end)


def main(start: datetime, end: datetime) -> None:
    s3 = source_client()
    for dataset in DATASETS:
        tables = read_window(s3, dataset, start, end)
        first = next(tables, None)
        if first is None:
            log.warning("%s: no files in %s to %s", dataset, start, end)
            continue

        # Every day's file must have the same columns; cast fails loudly if one doesn't.
        schema = first.schema
        batches = (
            batch
            for table in itertools.chain([first], tables)
            for batch in table.cast(schema).to_batches()
        )
        path, rows = write_raw_batches(
            batches, schema, source=SOURCE, table=dataset, load_date=end.date()
        )
        log.info("%s: %d rows -> %s", dataset, rows, path)


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--start", type=datetime.fromisoformat, required=True)
    parser.add_argument("--end", type=datetime.fromisoformat, required=True)
    args = parser.parse_args()
    main(args.start, args.end)
