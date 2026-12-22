"""Google Sheets: full load of the four trackers kept by hand."""

import argparse
import json
import logging
from datetime import date

import gspread
import pyarrow as pa

from extract.common import get_secret, write_raw

SOURCE = "google_sheets"

# Read in full every run: the sheets are small and have no column that shows what changed.
SHEETS = {
    "marketing_campaigns_promos": "1x4KXlbKWy0g5Jv5IXBmYTEw1dAPXh5AJtb0eEr-_Hjc",
    "courier_shifts_incentives": "1nzkq-u6ROrXRKOVCXyx5KmuvdyhJI-r3YZyk8wGb3sg",
    "restaurant_commission_contracts": "19-nTSoe4OFoGPpGmTFyjPmrkY0nzaVagUWhyt7lJmxU",
    "support_refunds_disputes": "1XO4gRrG4hWZGJd90C7ggw4s96xT2DPBu8RfMD8rfqbc",
}

log = logging.getLogger(__name__)


def to_table(rows: list[list[str]]) -> pa.Table:
    """First row is the header. Values stay text, exactly as typed; dbt sets the types."""
    header, *body = rows
    width = len(header)
    if len(set(header)) != width:
        raise ValueError(f"duplicate column names in header: {header}")
    if any(len(row) > width for row in body):
        raise ValueError("a row has more cells than the header")

    # Sheets drops empty cells at the end of a row.
    body = [row + [""] * (width - len(row)) for row in body]
    columns = list(zip(*body, strict=True)) or [()] * width
    return pa.table(
        {name: pa.array(values, pa.string()) for name, values in zip(header, columns, strict=True)}
    )


def main(load_date: date) -> None:
    credentials = json.loads(get_secret("google/service-account"))
    client = gspread.service_account_from_dict(credentials)

    for table, sheet_id in SHEETS.items():
        rows = client.open_by_key(sheet_id).sheet1.get_all_values()
        data = to_table(rows)
        path = write_raw(data, source=SOURCE, table=table, load_date=load_date)
        log.info("%s: %d rows -> %s", table, data.num_rows, path)


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--load-date", type=date.fromisoformat, required=True)
    main(parser.parse_args().load_date)
