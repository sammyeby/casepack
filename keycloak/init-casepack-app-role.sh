#!/bin/bash
# Creates the API's own database role, so the API doesn't connect as the PostgreSQL
# superuser (re-review 2026-12-12, B-6). Mounted at /docker-entrypoint-initdb.d/ and run
# once, when the database is first created. The role owns the casepack schema, which is
# all Flyway needs; it can't read Keycloak's database or run server-side programs.
# psql variables quote the name and password, so any characters in them are safe.
set -euo pipefail

: "${DB_APP_USER:?DB_APP_USER is required}"
: "${DB_APP_PASS:?DB_APP_PASS is required}"

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
  -v app_user="$DB_APP_USER" -v app_pass="$DB_APP_PASS" \
  -v app_db="$POSTGRES_DB" -v kc_db="${KC_DB_NAME:-keycloak}" <<-'EOSQL'
    SELECT format('CREATE ROLE %I LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION PASSWORD %L',
                  :'app_user', :'app_pass')
     WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = :'app_user')\gexec
    SELECT format('GRANT CONNECT ON DATABASE %I TO %I', :'app_db', :'app_user')\gexec
    SELECT format('ALTER SCHEMA public OWNER TO %I', :'app_user')\gexec
    SELECT format('REVOKE ALL ON DATABASE %I FROM PUBLIC', :'app_db')\gexec
    SELECT format('REVOKE ALL ON DATABASE %I FROM PUBLIC', :'kc_db')
     WHERE EXISTS (SELECT FROM pg_database WHERE datname = :'kc_db')\gexec
EOSQL
