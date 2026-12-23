from datetime import UTC, datetime

import pyarrow as pa
import pyarrow.parquet as pq

from extract import common, s3_events
from extract.s3_events import SCHEMAS, day_prefixes, in_window

START = datetime(2026, 12, 21, 6, 15, tzinfo=UTC)
END = datetime(2026, 12, 22, 6, 15, tzinfo=UTC)


def test_day_prefixes_look_back_three_days():
    assert day_prefixes("app_events", START, END) == [
        "cdebite/app_events/year=2026/month=12/day=18/",
        "cdebite/app_events/year=2026/month=12/day=19/",
        "cdebite/app_events/year=2026/month=12/day=20/",
        "cdebite/app_events/year=2026/month=12/day=21/",
        "cdebite/app_events/year=2026/month=12/day=22/",
    ]


def test_in_window_keeps_start_and_drops_end():
    arrived = [
        datetime(2026, 12, 21, 6, 14, tzinfo=UTC),  # before the window
        START,  # first moment: kept
        datetime(2026, 12, 22, 6, 14, tzinfo=UTC),  # late in the window: kept
        END,  # belongs to the next run
    ]
    data = pa.table({"event_id": ["a", "b", "c", "d"], "ingested_at": arrived})

    kept = in_window(data, "ingested_at", START, END)

    assert kept["event_id"].to_pylist() == ["b", "c"]


class NoNewFiles:
    def list_objects_v2(self, **_):
        return {}


class CaptureUpload:
    def __init__(self):
        self.files = {}

    def upload_file(self, path, bucket, key):
        self.files[key] = pq.read_table(path)


def test_quiet_day_still_writes_an_empty_file(monkeypatch):
    upload = CaptureUpload()
    monkeypatch.setenv("RAW_BUCKET", "raw")
    monkeypatch.setattr(s3_events, "source_client", NoNewFiles)
    monkeypatch.setattr(common.boto3, "client", lambda service: upload)

    s3_events.main(START, END)

    for dataset, schema in SCHEMAS.items():
        written = upload.files[f"s3_events/{dataset}/load_date=2026-12-22/{dataset}.parquet"]
        assert written.num_rows == 0
        assert written.column_names == schema.names + ["_loaded_at", "_source"]
