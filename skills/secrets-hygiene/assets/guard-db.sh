#!/bin/sh
# scripts/guard-db.sh: POSIX guard for Makefile/justfile stacks (Go, Rust, Ruby, PHP...).
#   db-deploy: sh scripts/guard-db.sh && migrate -database "$DATABASE_URL" up
# Same policy as guard-db.ts. Prints the hostname only.
var="${DB_URL_VAR:-DATABASE_URL}"
eval "raw=\${$var:-}"
[ -n "$raw" ] || { echo "guard-db: $var is not set." >&2; exit 1; }
case "$raw" in file:*|sqlite:*) echo "guard-db: ok (SQLite file)"; exit 0 ;; esac
host=$(printf '%s' "$raw" | sed -E 's#^[a-z][a-z0-9+.-]*://##; s#^[^@/]*@##; s#^\[([^]]*)\].*#\1#; s#[:/?].*$##' | tr '[:upper:]' '[:lower:]')
case "$host" in
  localhost|127.0.0.1|::1|0.0.0.0|host.docker.internal|*.localhost) echo "guard-db: ok (local $host)"; exit 0 ;;
esac
for h in $(printf '%s' "${DEV_DB_HOSTS:-}" | tr ',' ' '); do
  [ "$(printf '%s' "$h" | tr '[:upper:]' '[:lower:]')" = "$host" ] && { echo "guard-db: ok (listed dev host $host)"; exit 0; }
done
case "${CI:-}" in 1|true)
  [ "$(printf '%s' "${DEPLOY_DB_HOST:-}" | tr '[:upper:]' '[:lower:]')" = "$host" ] && { echo "guard-db: ok (deploy job for $host)"; exit 0; } ;;
esac
echo "guard-db: refusing to run against $host: not local and not a listed dev host. Remote databases are migrated by the deploy pipeline." >&2
exit 1
