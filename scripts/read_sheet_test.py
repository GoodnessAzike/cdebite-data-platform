import os
import gspread

key_file = os.path.expanduser("~/.cde_gsheets.json")
client = gspread.service_account(filename=key_file)

sheets = {"marketing_campaigns_promos": "1x4KXlbKWy0g5Jv5IXBmYTEw1dAPXh5AJtb0eEr-_Hjc",
"courier_shifts_incentives": "1nzkq-u6ROrXRKOVCXyx5KmuvdyhJI-r3YZyk8wGb3sg",
"restuarant_commission_contracts": "19-nTSoe4OFoGPpGmTFyjPmrkY0nzaVagUWhyt7lJmxU",
"support_refunds_disputes": "1XO4gRrG4hWZGJd90C7ggw4s96xT2DPBu8RfMD8rfqbc",}

for name, sheet_id in sheets.items():
    rows = client.open_by_key(sheet_id).sheet1.get_all_values()
    print(name)
    print("  columns:", rows[0])
    print("  rows:", len(rows) -1)
    print("  first row:", rows[1])
