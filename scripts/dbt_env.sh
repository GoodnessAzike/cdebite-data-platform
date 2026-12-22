# Loads dbt's Snowflake key from SSM into this terminal, without printing it.
# Use:  source scripts/dbt_env.sh   then   cd transform && dbt build
# On the server, Airflow sets the same variable from SSM with the EC2 role.

export DBT_SNOWFLAKE_PRIVATE_KEY="$(aws ssm get-parameter \
  --name /production/data-engineering/cdebite/snowflake/airflow-private-key \
  --with-decryption --query Parameter.Value --output text)"
export DBT_PROFILES_DIR=.
echo "dbt Snowflake key loaded (value hidden)"
