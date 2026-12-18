import csv
import os
import gspread

key_file = os.path.expanduser("~/.cde_gsheets.json")
client = gspread.service_account(filename=key_file)

rows = client.open_by_key("1XO4gRrG4hWZGJd90C7ggw4s96xT2DPBu8RfMD8rfqbc").sheet1.get_all_values()

with open("sample/support_refunds_disputes.csv", "w", newline="") as f:
    csv.writer(f).writerows(rows)

print("saved", len(rows) -1, "rows")