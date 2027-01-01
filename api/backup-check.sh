#!/usr/bin/env bash
set -euo pipefail
# Use only in the isolated CI service.
test "${CI:-}" = true
export PGPASSWORD=test PGUSER=postgres PGHOST=127.0.0.1
tmp=$(mktemp -d)
docker run --rm --network host -e PGUSER -e PGHOST -e PGPASSWORD postgres:17 pg_dump -Fc postgres > "$tmp/test.dump"
docker run --rm --network host -e PGUSER -e PGHOST -e PGPASSWORD postgres:17 createdb bejo_restore
docker run --rm -i --network host -e PGUSER -e PGHOST -e PGPASSWORD postgres:17 pg_restore --exit-on-error -d bejo_restore < "$tmp/test.dump"
for db in postgres bejo_restore; do
  for table in Entry Change Session Attachment; do
    docker run --rm --network host -e PGUSER -e PGHOST -e PGPASSWORD postgres:17 psql -XAt -v ON_ERROR_STOP=1 -d "$db" -c "SELECT row_to_json(t) FROM \"$table\" t ORDER BY 1::text, row_to_json(t)::text" >> "$tmp/$db"
  done
done
cmp "$tmp/postgres" "$tmp/bejo_restore"
echo "Restore verified"
