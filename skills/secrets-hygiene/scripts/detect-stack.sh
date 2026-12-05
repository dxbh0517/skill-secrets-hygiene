#!/bin/sh
# detect-stack.sh: read-only detection of a project's toolchain, hosting, data
# stores and quality gates. POSIX sh; needs only find, grep, sed, awk, git.
#
# Usage: detect-stack.sh [--hosts] [project-dir]
#   --hosts   also print database/cache hostnames found in env files
#             (default: provider class only). Never prints usernames,
#             passwords, tokens or full URLs.
#
# Output: one "key: value" line per finding, then "warn: ..." lines.
# Keys can repeat (for example one "db-url:" line per env variable).
# Exit 0 always unless the directory does not exist.
#
# This file is shared by several skills. The canonical copy lives in
# detect-stack.sh shared by several dxbh skills; keep the copies identical.

show_hosts=0
dir=.
for a in "$@"; do
  case "$a" in
    --hosts) show_hosts=1 ;;
    -h|--help) sed -n '2,15p' "$0"; exit 0 ;;
    *) dir="$a" ;;
  esac
done
[ -d "$dir" ] || { echo "detect-stack: no such directory: $dir" >&2; exit 2; }
cd "$dir" || exit 2

out() { printf '%s: %s\n' "$1" "$2"; }
warns=""
warn() { warns="${warns}warn: $1
"; }
has() { [ -e "$1" ]; }
# any file matching a glob at top level (globs passed unquoted by the caller)
any() { for f in "$@"; do [ -e "$f" ] && return 0; done; return 1; }
# a dependency name appears in package.json / pyproject / Cargo.toml / go.mod / Gemfile
dep() {
  for f in package.json */package.json apps/*/package.json packages/*/package.json \
           pyproject.toml requirements*.txt Cargo.toml go.mod Gemfile composer.json; do
    [ -f "$f" ] && grep -q "$1" "$f" 2>/dev/null && return 0
  done
  return 1
}

out root "$(pwd -P | sed 's|.*/||')"

# --- git host and CI ------------------------------------------------------
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  first_remote=$(git remote 2>/dev/null | grep -x origin || git remote 2>/dev/null | head -n1)
  remote_url=""
  [ -n "$first_remote" ] && remote_url=$(git remote get-url "$first_remote" 2>/dev/null)
  if [ -n "$remote_url" ]; then
    # strip scheme, credentials and path: https://<user>:<token>@<host>/o/r -> <host>
    host=$(printf '%s' "$remote_url" | sed -E 's#^[a-z+]+://##; s#^[^@/]*@##; s#[:/].*$##')
    case "$host" in
      github.com|*.github.com) out git-host github ;;
      gitlab.com|gitlab.*) out git-host gitlab ;;
      bitbucket.org) out git-host bitbucket ;;
      *) out git-host "other ($host)" ;;
    esac
  else
    out git-host "none (no remote configured)"
    warn "no git remote: 'pushed' and 'merged' checks cannot be trusted"
  fi
  if [ "$(git rev-parse --git-dir 2>/dev/null)" != "$(git rev-parse --git-common-dir 2>/dev/null)" ]; then
    out checkout "linked worktree"
  else
    out checkout "main"
  fi
  hp=$(git config --get core.hooksPath 2>/dev/null)
  [ -n "$hp" ] && out git-hooks-path "$hp"
else
  out git-host "not a git repository"
fi
if any .github/workflows/*.yml .github/workflows/*.yaml; then
  n=0; for f in .github/workflows/*.yml .github/workflows/*.yaml; do [ -f "$f" ] && n=$((n + 1)); done
  out ci "github-actions ($n workflows)"
fi
has .gitlab-ci.yml && out ci gitlab-ci
has .circleci/config.yml && out ci circleci
has bitbucket-pipelines.yml && out ci bitbucket-pipelines
has azure-pipelines.yml && out ci azure-pipelines
has .buildkite && out ci buildkite
any renovate.json .github/renovate.json renovate.json5 && out deps-bot renovate
has .github/dependabot.yml && out deps-bot dependabot

# --- languages and package managers ---------------------------------------
js_locks=0
has pnpm-lock.yaml && { out package-manager pnpm; js_locks=$((js_locks + 1)); }
has package-lock.json && { out package-manager npm; js_locks=$((js_locks + 1)); }
has yarn.lock && { out package-manager yarn; js_locks=$((js_locks + 1)); }
any bun.lockb bun.lock && { out package-manager bun; js_locks=$((js_locks + 1)); }
[ "$js_locks" -gt 1 ] && warn "$js_locks JavaScript lockfiles: pick one package manager and delete the others"
[ "$js_locks" -eq 0 ] && has package.json && out package-manager "unknown (package.json without lockfile)"
if has package.json; then
  pm_field=$(sed -n 's/.*"packageManager"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' package.json | head -n1)
  [ -n "$pm_field" ] && out package-manager-pin "$pm_field"
fi
has uv.lock && out package-manager uv
has poetry.lock && out package-manager poetry
has Pipfile.lock && out package-manager pipenv
has pdm.lock && out package-manager pdm
{ has pyproject.toml && ! any uv.lock poetry.lock Pipfile.lock pdm.lock; } && out package-manager "python (pyproject.toml, no lockfile)"
{ has requirements.txt && ! any uv.lock poetry.lock Pipfile.lock pdm.lock; } && out package-manager "pip (requirements.txt)"
has Cargo.lock && out package-manager cargo
any Cargo.toml && ! has Cargo.lock && out package-manager "cargo (no lockfile)"
has go.mod && out package-manager "go modules"
has Gemfile.lock && out package-manager bundler
has composer.lock && out package-manager composer
has mix.lock && out package-manager mix
has pubspec.yaml && out package-manager "dart/flutter pub"
any build.gradle build.gradle.kts && out package-manager gradle
has pom.xml && out package-manager maven
any ./*.csproj ./*.sln && out package-manager dotnet

# --- monorepo -------------------------------------------------------------
has pnpm-workspace.yaml && out monorepo pnpm-workspaces
has turbo.json && out monorepo turborepo
has nx.json && out monorepo nx
has lerna.json && out monorepo lerna
{ has package.json && grep -q '"workspaces"' package.json; } && out monorepo "package.json workspaces"
has go.work && out monorepo "go workspace"
{ has Cargo.toml && grep -q '^\[workspace\]' Cargo.toml; } && out monorepo "cargo workspace"
{ has pyproject.toml && grep -q 'tool.uv.workspace' pyproject.toml; } && out monorepo "uv workspace"

# --- version pins and task runners ----------------------------------------
any mise.toml .mise.toml mise/config.toml .config/mise.toml && out version-pin mise
has .tool-versions && out version-pin asdf/.tool-versions
any .nvmrc .node-version && out version-pin ".nvmrc/.node-version"
has .python-version && out version-pin .python-version
any rust-toolchain rust-toolchain.toml && out version-pin rust-toolchain
{ has package.json && grep -q '"engines"' package.json; } && out version-pin "package.json engines"
{ has go.mod && grep -q '^toolchain ' go.mod; } && out version-pin "go.mod toolchain"
has flake.nix && out version-pin nix-flake
has devbox.json && out version-pin devbox
has .devcontainer && out dev-env devcontainer
if any mise.toml .mise.toml && grep -q '^\[tasks' mise.toml .mise.toml 2>/dev/null; then out task-runner "mise tasks"; fi
any justfile Justfile .justfile && out task-runner just
any Makefile makefile GNUmakefile && out task-runner make
any Taskfile.yml Taskfile.yaml && out task-runner "go-task"
{ has package.json && grep -q '"scripts"' package.json; } && out task-runner "package.json scripts"
{ has pyproject.toml && grep -qE '^\[tool\.(poe|pdm\.scripts|hatch\.envs)' pyproject.toml; } && out task-runner "pyproject tasks"

# --- git hooks ------------------------------------------------------------
any lefthook.yml lefthook.yaml .lefthook.yml && out hooks lefthook
has .husky && out hooks husky
has .pre-commit-config.yaml && out hooks pre-commit
{ has .husky && any lefthook.yml lefthook.yaml; } && warn "both husky and lefthook present: core.hooksPath decides which runs"
{ [ -n "${hp:-}" ] && any lefthook.yml lefthook.yaml && [ "${hp#.husky}" != "$hp" ]; } && warn "core.hooksPath=$hp overrides lefthook; run 'lefthook install --reset-hooks-path' (or unset core.hooksPath)"
any .gitleaks.toml .gitleaksignore && out secret-scan gitleaks-config

# --- hosting --------------------------------------------------------------
any vercel.json vercel.ts .vercel/project.json apps/*/vercel.json apps/*/.vercel/project.json && out hosting vercel
any netlify.toml .netlify/state.json apps/*/netlify.toml && out hosting netlify
any wrangler.toml wrangler.json wrangler.jsonc apps/*/wrangler.toml apps/*/wrangler.jsonc && out hosting cloudflare-workers
has fly.toml && out hosting fly
has render.yaml && out hosting render
any railway.json railway.toml && out hosting railway
any app.yaml app.yml && grep -qs 'runtime:' app.yaml app.yml && out hosting google-app-engine
has amplify.yml && out hosting aws-amplify
any sst.config.ts serverless.yml serverless.yaml && out hosting aws-serverless
any Procfile && out hosting "procfile (heroku-style)"
any Dockerfile ./*/Dockerfile && out container dockerfile
any compose.yaml compose.yml docker-compose.yml docker-compose.yaml && out container compose
any k8s helm charts kustomization.yaml && out hosting kubernetes

# --- frameworks (from dependencies) ---------------------------------------
dep '"next"' && out framework next
dep '"astro"' && out framework astro
dep '"nuxt"' && out framework nuxt
dep '@sveltejs/kit' && out framework sveltekit
dep '@remix-run/' && out framework remix
dep '@react-router/dev' && out framework react-router
dep '@nestjs/core' && out framework nestjs
dep '"hono"' && out framework hono
dep '"vite"' && ! dep '"next"' && ! dep '"astro"' && out framework vite
{ has manage.py || dep 'django'; } && out framework django
dep 'fastapi' && out framework fastapi
dep 'flask' && out framework flask
dep 'rails' && has Gemfile && out framework rails
dep 'laravel/framework' && out framework laravel

# hosting may be linked only in a dashboard (git integration without a config file)
_h=$(any vercel.json vercel.ts .vercel/project.json apps/*/vercel.json netlify.toml wrangler.toml wrangler.jsonc fly.toml render.yaml railway.json railway.toml Procfile Dockerfile app.yaml amplify.yml sst.config.ts serverless.yml && echo y)
[ -z "$_h" ] && out hosting "none found in repo (may be linked in a host dashboard; ask)"

# --- mobile ---------------------------------------------------------------
dep '"expo"' && out mobile expo
has eas.json && out mobile-release eas
any ios/*.xcodeproj ios/*.xcworkspace apps/*/ios apps/ios ./*.xcodeproj && out mobile ios
any android/build.gradle android/build.gradle.kts android/app apps/*/android apps/android && out mobile android
has pubspec.yaml && out mobile flutter
any fastlane ios/fastlane android/fastlane && out mobile-release fastlane
has codemagic.yaml && out mobile-release codemagic

# --- database, ORM, migrations --------------------------------------------
schema=""
for f in prisma/schema.prisma schema.prisma */prisma/schema.prisma apps/*/prisma/schema.prisma packages/*/prisma/schema.prisma; do
  [ -f "$f" ] && { schema="$f"; break; }
done
if [ -n "$schema" ]; then
  prov=$(sed -n 's/^[[:space:]]*provider[[:space:]]*=[[:space:]]*"\([a-z]*\)".*/\1/p' "$schema" | grep -v prisma-client | grep -v '^$' | tail -n1)
  out orm "prisma (${prov:-unknown provider}, $schema)"
fi
any drizzle.config.ts drizzle.config.js drizzle.config.mjs ./*/drizzle.config.ts apps/*/drizzle.config.ts packages/*/drizzle.config.ts && out orm drizzle
any knexfile.js knexfile.ts && out orm knex
dep '"typeorm"' && out orm typeorm
dep '"sequelize"' && out orm sequelize
dep '"kysely"' && out orm kysely
any alembic.ini ./*/alembic.ini && out orm "sqlalchemy/alembic"
has manage.py && out orm django
dep 'sqlx' && has Cargo.toml && out orm sqlx
has diesel.toml && out orm diesel
any atlas.hcl && out migrations atlas
dep 'pressly/goose' && out migrations goose
dep 'golang-migrate' && out migrations golang-migrate
has supabase/config.toml && out db-tooling "supabase cli"
any ./*.sqlite ./*.sqlite3 ./*.db prisma/*.db && out db-file sqlite

# --- cache, queue, auth (dependencies) ------------------------------------
dep '@upstash/redis' && out cache "upstash (rest client)"
dep '"ioredis"' && out cache "redis (ioredis)"
dep '"redis"' && out cache "redis (node-redis)"
dep '^redis' && has pyproject.toml && out cache "redis (python)"
dep '@upstash/qstash' && out queue qstash
dep '"bullmq"' && out queue bullmq
dep '"inngest"' && out queue inngest
dep '@trigger.dev' && out queue trigger.dev
dep 'celery' && out queue celery
dep '@upstash/ratelimit' && out ratelimit upstash
dep '"better-auth"' && out auth better-auth
dep '"next-auth"' && out auth next-auth
dep '@auth/core' && out auth authjs
dep '@clerk/' && out auth clerk
dep '@supabase/supabase-js' && out auth-or-db supabase-js
dep '@neondatabase/serverless' && out db-driver neon-serverless

# --- env files: provider classes, never values ----------------------------
classify() { # host -> provider class
  case "$1" in
    localhost|127.0.0.1|::1|0.0.0.0|host.docker.internal|postgres|db|database|redis|mysql) echo local ;;
    *.neon.tech|*.neon.build) echo neon ;;
    *.supabase.co|*.supabase.com) echo supabase ;;
    *.psdb.cloud|*.planetscale.com) echo planetscale ;;
    *.rds.amazonaws.com) echo aws-rds ;;
    *.turso.io) echo turso ;;
    *.upstash.io) echo upstash ;;
    *.railway.app|*.rlwy.net) echo railway ;;
    *.render.com) echo render ;;
    *.flycast|*.fly.dev|*.internal) echo fly ;;
    *.aivencloud.com) echo aiven ;;
    *.cockroachlabs.cloud) echo cockroach ;;
    *.xata.sh) echo xata ;;
    *.mongodb.net) echo mongodb-atlas ;;
    *.redis-cloud.com|*.redislabs.com) echo redis-cloud ;;
    *.prisma-data.net) echo prisma-accelerate ;;
    *) echo "remote-other" ;;
  esac
}
env_files=""
for f in .env .env.*; do
  [ -f "$f" ] || continue
  case "$f" in *.example|*.sample|*.template|*.dist) continue ;; esac
  env_files="$env_files $f"
done
for f in $env_files; do
  [ -f "$f" ] || continue
  out env-file "$f"
  # VAR=scheme://[user[:pass]@]host[:port]/... ; print VAR, scheme, provider class
  grep -E '^[[:space:]]*(export[[:space:]]+)?[A-Za-z_][A-Za-z0-9_]*=["'"'"']?[a-z][a-z0-9+.-]*://' "$f" 2>/dev/null |
  while IFS= read -r line; do
    var=$(printf '%s' "$line" | sed -E 's/^[[:space:]]*(export[[:space:]]+)?([A-Za-z_][A-Za-z0-9_]*)=.*/\2/')
    rest=$(printf '%s' "$line" | sed -E 's/^[^=]*=["'"'"']?//')
    scheme=$(printf '%s' "$rest" | sed -E 's#^([a-z][a-z0-9+.-]*)://.*#\1#')
    case "$scheme" in
      postgres|postgresql|mysql|mariadb|mongodb|mongodb+srv|redis|rediss|libsql|sqlserver|cockroachdb|prisma|prisma+postgres) ;;
      https|http)
        case "$var" in *REDIS*|*UPSTASH*|*DATABASE*|*DB_*|*_DB|*TURSO*|*LIBSQL*) ;; *) continue ;; esac ;;
      *) continue ;;
    esac
    h=$(printf '%s' "$rest" | sed -E 's#^[a-z][a-z0-9+.-]*://##; s#^[^@/]*@##; s#[:/?"'"'"'].*$##')
    cls=$(classify "$h")
    if [ "$show_hosts" -eq 1 ]; then
      out db-url "$f $var -> $scheme $cls ($h)"
    else
      out db-url "$f $var -> $scheme $cls"
    fi
  done
done
for f in $env_files; do
  [ -f "$f" ] || continue
  case "$f" in
    .env.production*|.env.prod*|*.bak|*.backup|*.old|*.orig) warn "$f looks like a production or backup env file on disk: move it to a secret manager" ;;
  esac
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1 && git ls-files --error-unmatch "$f" >/dev/null 2>&1; then
    warn "$f is tracked by git"
  fi
done
# remote (non-local) DB URLs in local env files are the single biggest risk
for f in $env_files; do
  [ -f "$f" ] || continue
  case "$f" in .env.production*|.env.prod*) continue ;; esac
  dbre='^[[:space:]]*(export[[:space:]]+)?[A-Z_]*(DATABASE|POSTGRES|DB)[A-Z_]*=["'"'"']?(postgres|postgresql|mysql|mariadb|libsql)://'
  if grep -Eq "$dbre" "$f" 2>/dev/null; then
    grep -E "$dbre" "$f" |
      sed -E 's#^[^=]*=["'"'"']?[a-z+]*://##; s#^[^@/]*@##; s#[:/?"'"'"'].*$##' |
      while IFS= read -r h; do
        c=$(classify "$h")
        [ "$c" != local ] && echo "warn: $f points a database variable at a remote host ($c); local work should use a local or dev-branch database"
      done
  fi
done | sort -u | while IFS= read -r l; do printf '%s\n' "$l"; done

[ -f .env.example ] || [ -f .env.sample ] || [ -f .env.template ] || { [ -n "$env_files" ] && warn "env files exist but no committed .env.example"; }
{ has .gitignore && grep -qE '^\.env' .gitignore; } || { [ -n "$env_files" ] && warn ".env files are not covered by .gitignore"; }

printf '%s' "$warns"
exit 0
