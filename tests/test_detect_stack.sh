#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2086,SC2329  # ok/bad helpers never fail; runner strings split on purpose; trap-invoked cleanup
# Fixture test for shared/detect-stack.sh: detection and "never print secrets".
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd -P)"
script="$here/skills/secrets-hygiene/scripts/detect-stack.sh"
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
fail=0
has()  { if grep -Eq "$1" "$2"; then echo "ok   $3"; else echo "FAIL $3"; fail=1; fi; }
hasnt(){ if grep -Eq "$1" "$2"; then echo "FAIL $3"; fail=1; else echo "ok   $3"; fi; }

# --- JS app on Vercel + Neon + Upstash, with two lockfiles and a husky path ----
a="$t/js"; mkdir -p "$a/prisma" "$a/.github/workflows" "$a/.husky"
git -c init.defaultBranch=main init -q "$a"
git -C "$a" remote add origin "https://user:ghp_SECRETTOKEN123@github.com/acme/shop.git"
git -C "$a" config core.hooksPath .husky/_
cat > "$a/package.json" <<'EOF'
{ "name": "shop", "packageManager": "pnpm@10.0.0",
  "scripts": { "dev": "next dev" },
  "dependencies": { "@upstash/redis": "1", "better-auth": "1", "next": "16" } }
EOF
touch "$a/pnpm-lock.yaml" "$a/package-lock.json" "$a/vercel.json" "$a/lefthook.yml" "$a/.github/workflows/ci.yml" "$a/mise.toml"
printf 'datasource db {\n  provider = "postgresql"\n}\n' > "$a/prisma/schema.prisma"
cat > "$a/.env.local" <<'EOF'
DATABASE_URL="postgresql://neondb_owner:SuperSecretPw1@ep-cool-name-123456.us-east-1.aws.neon.tech/neondb?sslmode=require"
SHADOW_DATABASE_URL=
UPSTASH_REDIS_REST_URL="https://fine-cat-12345.upstash.io"
UPSTASH_REDIS_REST_TOKEN="AXXXSECRETUPSTASHTOKEN"
REDIS_URL=rediss://default:RedisPw999@fine-cat-12345.upstash.io:6379
BETTER_AUTH_SECRET=abc123notprinted
EOF
cat > "$a/.env.production" <<'EOF'
DATABASE_URL=postgres://u:ProdPw777@db.abcdefghijk.supabase.co:5432/postgres
EOF
printf '.env*\n!.env.example\n' > "$a/.gitignore"
out="$t/js.txt"; sh "$script" "$a" > "$out"; cat "$out"
has '^git-host: github$' "$out" "github detected from remote"
has '^package-manager: pnpm$' "$out" "pnpm"
has 'warn: 2 JavaScript lockfiles' "$out" "two lockfiles warned"
has '^hosting: vercel$' "$out" "vercel"
has '^orm: prisma \(postgresql' "$out" "prisma + provider"
has '^cache: upstash' "$out" "upstash"
has '^auth: better-auth$' "$out" "better-auth"
has 'db-url: .env.local DATABASE_URL -> postgresql neon$' "$out" "neon url classified"
has 'db-url: .env.local REDIS_URL -> rediss upstash$' "$out" "redis url classified"
has 'db-url: .env.production DATABASE_URL -> postgres supabase$' "$out" "supabase url classified"
has 'warn: .env.local points a database variable at a remote host \(neon\)' "$out" "remote db in local env warned"
has 'warn: .env.production looks like a production' "$out" "prod env file warned"
has 'core.hooksPath=.husky/_ overrides lefthook' "$out" "husky hooksPath conflict warned"
has 'warn: env files exist but no committed .env.example' "$out" "missing .env.example warned"
hasnt 'SECRET|Secret|Pw1|Pw999|Pw777|ghp_|abc123|neondb_owner|ep-cool' "$out" "no secrets, users or endpoint ids printed"
sh "$script" --hosts "$a" > "$t/hosts.txt"
has 'ep-cool-name-123456' "$t/hosts.txt" "--hosts prints hostnames"
hasnt 'SuperSecretPw1|neondb_owner|RedisPw999' "$t/hosts.txt" "--hosts still hides credentials"

# --- Python service on Fly with uv, SQLite and a local Postgres ---------------
p="$t/py"; mkdir -p "$p"
touch "$p/uv.lock" "$p/fly.toml" "$p/alembic.ini" "$p/justfile" "$p/.pre-commit-config.yaml" "$p/app.sqlite"
printf '[project]\nname="svc"\ndependencies=["redis"]\n' > "$p/pyproject.toml"
printf 'DATABASE_URL=postgresql://dev:dev@localhost:5432/svc\n' > "$p/.env"
out="$t/py.txt"; sh "$script" "$p" > "$out"; cat "$out"
has '^package-manager: uv$' "$out" "uv"
has '^hosting: fly$' "$out" "fly"
has '^orm: sqlalchemy/alembic$' "$out" "alembic"
has '^task-runner: just$' "$out" "just"
has '^hooks: pre-commit$' "$out" "pre-commit framework"
has '^db-file: sqlite$' "$out" "sqlite file"
has 'db-url: .env DATABASE_URL -> postgresql local$' "$out" "local postgres classified"
hasnt 'remote host' "$out" "no remote warning for local db"
has '^git-host: not a git repository$' "$out" "non-git dir handled"

# --- Go + Cloudflare + GitLab ------------------------------------------------------
c="$t/go"; mkdir -p "$c"
git -c init.defaultBranch=main init -q "$c"
git -C "$c" remote add origin git@gitlab.com:acme/edge.git
touch "$c/go.mod" "$c/go.sum" "$c/wrangler.toml" "$c/.gitlab-ci.yml" "$c/Makefile"
out="$t/go.txt"; sh "$script" "$c" > "$out"; cat "$out"
has '^git-host: gitlab$' "$out" "gitlab via ssh remote"
has '^ci: gitlab-ci$' "$out" "gitlab ci"
has '^hosting: cloudflare-workers$' "$out" "cloudflare"
has '^package-manager: go modules$' "$out" "go"
has '^task-runner: make$' "$out" "make"

exit $fail
