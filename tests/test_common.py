from datetime import UTC, date, datetime

import pyarrow as pa
import pytest

from extract.common import add_metadata, raw_key
from extract.sheets import to_table


def test_raw_key():
    key = raw_key("google_sheets", "support_refunds_disputes", date(2026, 12, 21))
    assert key == (
        "google_sheets/support_refunds_disputes/load_date=2026-12-21/support_refunds_disputes.parquet"
    )


def test_add_metadata():
    loaded_at = datetime(2026, 12, 21, 6, 15, tzinfo=UTC)
    data = add_metadata(
        pa.table({"id": ["1", "2"]}), source="supabase", table="orders", loaded_at=loaded_at
    )

    assert data.column_names == ["id", "_loaded_at", "_source"]
    assert data["_source"].to_pylist() == ["supabase.orders"] * 2
    assert data["_loaded_at"].to_pylist() == [loaded_at] * 2


def test_to_table_keeps_text_as_typed():
    data = to_table([["ticket_id", "refund_amount"], ["007", "5.50"]])

    assert data.to_pylist() == [{"ticket_id": "007", "refund_amount": "5.50"}]
    assert data.schema.field("refund_amount").type == pa.string()


def test_to_table_header_only():
    assert to_table([["ticket_id", "status"]]).num_rows == 0


def test_to_table_pads_short_rows():
    data = to_table([["ticket_id", "reason", "status"], ["1", "late"]])

    assert data.to_pylist() == [{"ticket_id": "1", "reason": "late", "status": ""}]


def test_to_table_rejects_duplicate_columns():
    with pytest.raises(ValueError, match="duplicate"):
        to_table([["id", "id"], ["1", "2"]])
