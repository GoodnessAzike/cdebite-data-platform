"""Steps every extract shares: reading secrets and writing Parquet to the raw bucket."""

import os
import tempfile
from collections.abc import Iterable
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


LOADED_AT = pa.timestamp("us", tz="UTC")


def add_metadata(data: pa.Table, *, source: str, table: str, loaded_at: datetime) -> pa.Table:
    """Add when the pipeline wrote each row, and where it came from."""
    rows = data.num_rows
    data = data.append_column("_loaded_at", pa.repeat(pa.scalar(loaded_at, LOADED_AT), rows))
    return data.append_column("_source", pa.repeat(pa.scalar(f"{source}.{table}"), rows))


def write_raw(data: pa.Table, *, source: str, table: str, load_date: date) -> tuple[str, int]:
    """Write one table to the raw bucket. A rerun for the same date overwrites the same file."""
    return write_raw_batches(
        data.to_batches(), data.schema, source=source, table=table, load_date=load_date
    )


def write_raw_batches(
    batches: Iterable[pa.RecordBatch],
    schema: pa.Schema,
    *,
    source: str,
    table: str,
    load_date: date,
) -> tuple[str, int]:
    """Stream batches into one Parquet file, then upload it. Memory holds one batch at a time.

    Returns the S3 path and the number of rows written.
    """
    bucket = os.environ["RAW_BUCKET"]
    key = raw_key(source, table, load_date)
    loaded_at = datetime.now(UTC)
    rows = 0

    with tempfile.NamedTemporaryFile(suffix=".parquet") as file:
        out_schema = schema.append(pa.field("_loaded_at", LOADED_AT)).append(
            pa.field("_source", pa.string())
        )
        with pq.ParquetWriter(file.name, out_schema) as writer:
            for batch in batches:
                data = pa.Table.from_batches([batch], schema=schema)
                writer.write_table(
                    add_metadata(data, source=source, table=table, loaded_at=loaded_at)
                )
                rows += batch.num_rows
        boto3.client("s3").upload_file(file.name, bucket, key)

    return f"s3://{bucket}/{key}", rows
