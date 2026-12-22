from load.snowflake import RAW_TABLES, target_table


def test_all_twelve_raw_tables():
    assert len(RAW_TABLES) == 12
    assert len(set(RAW_TABLES)) == 12


def test_target_table_name():
    assert target_table("supabase", "orders") == "SUPABASE_ORDERS"
