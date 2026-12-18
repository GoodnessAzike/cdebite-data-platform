# Load the Supabase login from ~/.cde_supabase into this Terminal, without printing it.
# Use:  source ~/Projects/cde-capstone/scripts/supabase_env.sh
#
# Postgres tools (psql, DuckDB, Python) all read these standard names:
#   PGHOST, PGUSER, PGPASSWORD, PGDATABASE, PGPORT
# so after this, they can connect with no password typed anywhere.

eval "$(python3 -I - <<'PY'
import json, os, shlex
d = json.load(open(os.path.expanduser("~/.cde_supabase")))
pairs = {
    "PGHOST": d["host"],
    "PGUSER": d["username"],
    "PGPASSWORD": d["password"],
    "PGDATABASE": d["database_name"],
    "PGPORT": "5432",
}
print(" ".join(f"export {k}={shlex.quote(str(v))};" for k, v in pairs.items()))
PY
)"
echo "Supabase login loaded for $PGUSER at $PGHOST (password hidden)"
