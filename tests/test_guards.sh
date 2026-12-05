#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2086,SC2329  # ok/bad helpers never fail; runner strings split on purpose; trap-invoked cleanup
# Same cases against the TypeScript, Python and POSIX guards in skills/secrets-hygiene/assets.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd -P)"
a="$here/skills/secrets-hygiene/assets"
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
cp "$a/guard-db.ts" "$t/guard-db.mts"   # .mts so Node strips types without a package.json
runners=("sh $a/guard-db.sh" "python3 -I $a/guard_db.py")
if node -e 'process.exit(+process.versions.node.split(".")[0] >= 23 ? 0 : 1)' 2>/dev/null; then
  runners+=("node --no-warnings $t/guard-db.mts")
else
  echo "skip: TypeScript guard needs Node 23+ (type stripping)"
fi
fail=0
case_() { # want(ok|refuse) description env...
  local want="$1" d="$2"; shift 2
  for r in "${runners[@]}"; do
    local out rc got
    out="$(env -i PATH="$PATH" "$@" $r 2>&1)" && rc=0 || rc=$?
    got=ok; [[ $rc -ne 0 ]] && got=refuse
    if [[ $got == "$want" ]] && [[ $out != *secretpw* ]]; then echo "ok   [${r%% *}] $d"
    else echo "FAIL [${r%% *}] $d -> $got: $out"; fail=1; fi
  done
}
P=secretpw
case_ ok     "local postgres"                 DATABASE_URL="postgres://dev:$P@127.0.0.1:5432/app"
case_ ok     "localhost"                      DATABASE_URL="postgresql://dev:$P@localhost/app"
case_ ok     "sqlite file"                    DATABASE_URL="file:./dev.db"
case_ refuse "remote host"                    DATABASE_URL="postgres://u:$P@ep-x.eu.aws.neon.tech/db"
case_ refuse "remote host with pulled VERCEL_ENV" DATABASE_URL="postgres://u:$P@ep-x.eu.aws.neon.tech/db" VERCEL=1 VERCEL_ENV=production
case_ refuse "CI but no DEPLOY_DB_HOST"       DATABASE_URL="postgres://u:$P@db.example.com/db" CI=1
case_ refuse "DEPLOY_DB_HOST without CI"      DATABASE_URL="postgres://u:$P@db.example.com/db" DEPLOY_DB_HOST=db.example.com
case_ ok     "deploy job for exact host"      DATABASE_URL="postgres://u:$P@db.example.com/db" CI=1 DEPLOY_DB_HOST=db.example.com
case_ refuse "deploy job, different host"     DATABASE_URL="postgres://u:$P@db.example.com/db" CI=1 DEPLOY_DB_HOST=other.example.com
case_ ok     "listed dev host"                DATABASE_URL="postgres://u:$P@ep-dev.neon.tech/db" DEV_DB_HOSTS="ep-dev.neon.tech, foo"
case_ refuse "unset"
case_ ok     "custom variable name"           DB_URL_VAR=DIRECT_URL DIRECT_URL="postgres://dev:$P@127.0.0.1/app"
exit $fail
