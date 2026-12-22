"""Supabase (Postgres): the six app tables.

Tables with `updated_at` are read for the run's window only, so a rerun gives the same rows.
The others have no column that shows what changed, so they are read in full.
"""

import argparse
import json
import logging
from collections.abc import Iterator
from dataclasses import dataclass
from datetime import datetime

import psycopg
import pyarrow as pa
from psycopg import sql
from psycopg.types.string import TextLoader

from extract.common import get_secret, write_raw_batches

SOURCE = "supabase"
SCHEMA = "cde_capstone_project"
BATCH_SIZE = 10_000


@dataclass(frozen=True)
class Table:
    name: str
    window_column: str | None = None  # None: read in full


TABLES = (
    Table("users", "updated_at"),
    Table("restaurants", "updated_at"),
    Table("orders", "updated_at"),
    Table("payments", "updated_at"),
    Table("couriers"),
    Table("order_items"),
)

# uuid and numeric are read as text: exact, no rounding. dbt sets the final types.
ARROW_TYPES = {
    "uuid": pa.string(),
    "numeric": pa.string(),
    "varchar": pa.string(),
    "bpchar": pa.string(),
    "text": pa.string(),
    "int2": pa.int16(),
    "int4": pa.int32(),
    "int8": pa.int64(),
    "float8": pa.float64(),
    "bool": pa.bool_(),
    "date": pa.date32(),
    "timestamp": pa.timestamp("us"),
    "timestamptz": pa.timestamp("us", tz="UTC"),
}

log = logging.getLogger(__name__)


def build_query(table: Table) -> sql.Composed:
    query = sql.SQL("SELECT * FROM {}").format(sql.Identifier(SCHEMA, table.name))
    if table.window_column is None:
        return query
    window = sql.SQL(" WHERE {col} >= %(start)s AND {col} < %(end)s")
    return query + window.format(col=sql.Identifier(table.window_column))


def connect() -> psycopg.Connection:
    login = json.loads(get_secret("supabase/credentials"))
    conn = psycopg.connect(
        host=login["host"],
        port=5432,  # session pooler: server-side cursors need a session
        user=login["username"],
        password=login["password"],
        dbname=login["database_name"],
        sslmode="require",
        connect_timeout=10,
    )
    conn.read_only = True
    for pg_type in ("uuid", "numeric"):
        conn.adapters.register_loader(pg_type, TextLoader)
    return conn


def arrow_schema(cursor: psycopg.Cursor) -> pa.Schema:
    fields = []
    for column in cursor.description:
        type_name = cursor.adapters.types[column.type_code].name
        if type_name not in ARROW_TYPES:
            raise ValueError(f"no Arrow type for {column.name} ({type_name})")
        fields.append(pa.field(column.name, ARROW_TYPES[type_name]))
    return pa.schema(fields)


def read_batches(cursor: psycopg.Cursor, schema: pa.Schema) -> Iterator[pa.RecordBatch]:
    while rows := cursor.fetchmany(BATCH_SIZE):
        columns = zip(*rows, strict=True)
        arrays = [
            pa.array(values, field.type) for values, field in zip(columns, schema, strict=True)
        ]
        yield pa.record_batch(arrays, schema=schema)


def extract_table(
    conn: psycopg.Connection, table: Table, *, start: datetime, end: datetime
) -> tuple[str, int]:
    # A named cursor is server-side: Postgres holds the rows and sends one batch at a time.
    with conn.cursor(name=f"extract_{table.name}") as cursor:
        params = {"start": start, "end": end} if table.window_column else None
        cursor.execute(build_query(table), params)
        schema = arrow_schema(cursor)
        return write_raw_batches(
            read_batches(cursor, schema),
            schema,
            source=SOURCE,
            table=table.name,
            load_date=end.date(),
        )


def main(start: datetime, end: datetime) -> None:
    with connect() as conn:
        for table in TABLES:
            path, rows = extract_table(conn, table, start=start, end=end)
            log.info("%s: %d rows -> %s", table.name, rows, path)


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--start", type=datetime.fromisoformat, required=True)
    parser.add_argument("--end", type=datetime.fromisoformat, required=True)
    args = parser.parse_args()
    main(args.start, args.end)
