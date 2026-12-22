from extract.supabase import TABLES, Table, build_query


def test_window_query():
    query = build_query(Table("orders", "updated_at")).as_string()
    assert query == (
        'SELECT * FROM "cde_capstone_project"."orders"'
        ' WHERE "updated_at" >= %(start)s AND "updated_at" < %(end)s'
    )


def test_full_load_query():
    query = build_query(Table("couriers")).as_string()
    assert query == 'SELECT * FROM "cde_capstone_project"."couriers"'


def test_tables_without_updated_at_are_full_loads():
    full = {t.name for t in TABLES if t.window_column is None}
    assert full == {"couriers", "order_items"}
