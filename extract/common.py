"""Steps every extract shares: reading secrets and writing Parquet to the raw bucket."""

import os
from datetime import UTC, date, datetime

import boto3
import pyarrow as pa
import pyarrow.parquet as pq

SSM_PREFIX = "/production/data-engineering/cdebite"


def get_secret(name: str) -> str:
    """Read a SecureString under the CDEBite SSM path, e.g. "google/service-account"."""
    response = boto3.client("ssm").get_parameter(Name=f"{SSM_PREFIX}/{name}", WithDecryption=True)
    return response["Parameter"]["Value"]


def raw_key(source: str, table: str, load_date: date) -> str:
    return f"{source}/{table}/load_date={load_date.isoformat()}/{table}.parquet"


def add_metadata(data: pa.Table, *, source: str, table: str, loaded_at: datetime) -> pa.Table:
    """Add when the pipeline wrote each row, and where it came from."""
    rows = data.num_rows
    loaded = pa.scalar(loaded_at, type=pa.timestamp("us", tz="UTC"))
    data = data.append_column("_loaded_at", pa.repeat(loaded, rows))
    return data.append_column("_source", pa.repeat(pa.scalar(f"{source}.{table}"), rows))


def write_raw(data: pa.Table, *, source: str, table: str, load_date: date) -> str:
    """Write one table to the raw bucket. A rerun for the same date overwrites the same file."""
    bucket = os.environ["RAW_BUCKET"]
    key = raw_key(source, table, load_date)
    data = add_metadata(data, source=source, table=table, loaded_at=datetime.now(UTC))

    buffer = pa.BufferOutputStream()
    pq.write_table(data, buffer)
    boto3.client("s3").put_object(Bucket=bucket, Key=key, Body=buffer.getvalue().to_pybytes())
    return f"s3://{bucket}/{key}"
