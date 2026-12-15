#!/usr/bin/env bash
# Run full Fairyland Postgres setup in order.
# Usage:
#   chmod +x infra/postgres/setup_sequential.sh
#   PGHOST=localhost PGPORT=5432 PGUSER=fairyland PGPASSWORD=fairyland ./infra/postgres/setup_sequential.sh

set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export PGHOST="${PGHOST:-localhost}"
export PGPORT="${PGPORT:-5432}"
export PGUSER="${PGUSER:-fairyland}"
export PGPASSWORD="${PGPASSWORD:-fairyland}"

echo "==> Running setup_sequential.sql via psql (${PGUSER}@${PGHOST}:${PGPORT})..."
psql -d postgres -v ON_ERROR_STOP=1 -f "${DIR}/setup_sequential.sql"
echo "==> Done. jdbc:postgresql://${PGHOST}:${PGPORT}/fairylandb"