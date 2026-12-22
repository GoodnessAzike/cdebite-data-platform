from datetime import UTC, datetime

import pyarrow as pa

from extract.s3_events import day_prefixes, in_window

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
