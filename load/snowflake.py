"""Copy one day's raw files into Snowflake RAW tables, one table per source table.

A rerun replaces that day: in one transaction, the rows that came from the file are deleted
and the file is copied again, so a rerun never duplicates rows.
"""

import argparse
import logging
from datetime import date

import snowflake.connector
from cryptography.hazmat.primitives import serialization

from extract import s3_events, sheets, supabase
from extract.common import get_secret, raw_key

ACCOUNT = "EPGXFRF-OL23251"
STAGE = "@CDEBITE.RAW.RAW_BUCKET"
FILE_FORMAT = "CDEBITE.RAW.PARQUET"

# Every (source, table) the extracts write.
RAW_TABLES = (
    [(sheets.SOURCE, name) for name in sheets.SHEETS]
    + [(supabase.SOURCE, table.name) for table in supabase.TABLES]
    + [(s3_events.SOURCE, name) for name in s3_events.DATASETS]
)

log = logging.getLogger(__name__)


def connect() -> snowflake.connector.SnowflakeConnection:
    pem = get_secret("snowflake/airflow-private-key").encode()
    key = serialization.load_pem_private_key(pem, password=None).private_bytes(
        serialization.Encoding.DER,
        serialization.PrivateFormat.PKCS8,
        serialization.NoEncryption(),
    )
    return snowflake.connector.connect(
        account=ACCOUNT,
        user="AIRFLOW_SVC",
        private_key=key,
        role="CDEBITE_LOADER",
        warehouse="CDEBITE_WH",
        database="CDEBITE",
        schema="RAW",
    )


def target_table(source: str, table: str) -> str:
    return f"{source}_{table}".upper()


def create_if_missing(cursor, target: str, folder: str) -> None:
    """Columns come from the Parquet files themselves, plus _FILE_NAME to know each row's file."""
    cursor.execute(
        f"""
        CREATE TABLE IF NOT EXISTS {target} USING TEMPLATE (
            -- ORDER_ID here is INFER_SCHEMA's column position, not an order.
            SELECT ARRAY_AGG(OBJECT_CONSTRUCT(*)) WITHIN GROUP (ORDER BY ORDER_ID)
            FROM TABLE(INFER_SCHEMA(
                LOCATION => '{STAGE}/{folder}',
                FILE_FORMAT => '{FILE_FORMAT}',
                IGNORE_CASE => TRUE
            ))
        )
        """
    )
    cursor.execute(f"ALTER TABLE {target} ADD COLUMN IF NOT EXISTS _FILE_NAME STRING")


def replace_day(cursor, target: str, key: str) -> int:
    """Delete the rows from this file and copy it again, in one transaction.

    Returns the number of rows loaded.
    """
    cursor.execute("BEGIN")
    cursor.execute(f"DELETE FROM {target} WHERE _FILE_NAME = %s", (key,))
    cursor.execute(
        f"""
        COPY INTO {target}
        FROM {STAGE}
        FILES = ('{key}')
        FILE_FORMAT = (FORMAT_NAME = '{FILE_FORMAT}')
        MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
        INCLUDE_METADATA = (_FILE_NAME = METADATA$FILENAME)
        FORCE = TRUE
        ON_ERROR = ABORT_STATEMENT
        """
    )
    rows = sum(result[3] for result in cursor.fetchall())  # rows_loaded per file
    cursor.execute("COMMIT")
    return rows


def main(load_date: date) -> None:
    with connect() as conn, conn.cursor() as cursor:
        for source, table in RAW_TABLES:
            key = raw_key(source, table, load_date)
            target = target_table(source, table)
            create_if_missing(cursor, target, f"{source}/{table}/")
            rows = replace_day(cursor, target, key)
            log.info("%s: %d rows from %s", target, rows, key)


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--load-date", type=date.fromisoformat, required=True)
    main(parser.parse_args().load_date)
