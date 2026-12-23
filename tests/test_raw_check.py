from datetime import date

from load.snowflake import RAW_TABLES
from monitor.raw_check import EXPECTED, missing_files


class FakeS3:
    def __init__(self, keys):
        self.keys = keys

    def list_objects_v2(self, Bucket, Prefix, MaxKeys):
        return {"KeyCount": sum(key.startswith(Prefix) for key in self.keys)}


def test_expects_every_table_the_load_copies():
    assert EXPECTED == [f"{source}/{table}" for source, table in RAW_TABLES]


def test_missing_files_names_only_the_absent_tables():
    keys = [
        "supabase/orders/load_date=2026-12-23/orders.parquet",
        "supabase/users/load_date=2026-12-22/users.parquet",
    ]
    missing = missing_files(
        FakeS3(keys), "raw", date(2026, 12, 23), ["supabase/orders", "supabase/users"]
    )
    assert missing == ["supabase/users"]
