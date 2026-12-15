#!/usr/bin/env bash
# Idempotent: creates hub_db (hub_app) for integration-hub and reporting_db (reporting_app) for reporting-engine, each
# owned by its own role with the password from the mounted secrets. Each service owns its database and no other role
# can connect (ADR-0013: separate service databases). Runs on an empty volume from 20-tenant-databases.sh; on an existing
# volume:  docker compose exec postgres bash /opt/erp-ops/ensure-integration-databases.sh
set -euo pipefail
ensure() { # <role> <database> <secret file>
  local pw; pw="$(cat "$3")"
  psql -v ON_ERROR_STOP=1 --username postgres --dbname postgres -v role="$1" -v db="$2" -v pw="$pw" <<'SQL'
SELECT format('CREATE ROLE %I LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION', :'role')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = :'role') \gexec
ALTER ROLE :"role" PASSWORD :'pw';
SELECT format('CREATE DATABASE %I OWNER %I', :'db', :'role')
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = :'db') \gexec
REVOKE CONNECT, TEMPORARY ON DATABASE :"db" FROM PUBLIC;
GRANT CONNECT, TEMPORARY ON DATABASE :"db" TO :"role";
SQL
}
ensure hub_app hub_db /run/secrets/hub_db_password
ensure reporting_app reporting_db /run/secrets/reporting_db_password
