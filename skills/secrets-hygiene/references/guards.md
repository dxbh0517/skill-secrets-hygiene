# Production guards for local tools

## Why allow-list

A deny-list (`PROD_DB_HOSTS` in a shell profile) only protects shells that
loaded that profile. A new laptop, a CI runner, an agent sandbox or a fresh
worktree without it fails open. An allow-list fails closed: anything not
known to be local is refused.

## Why not "skip the guard when VERCEL_ENV (or similar) is set"

Host CLIs that pull env into local files often include the host's system
variables (`VERCEL_ENV`, `VERCEL`, `VERCEL_URL`, ...). Tools that auto-load
env files then export them into every command. A guard that trusts their
presence is disabled on exactly the machine it should protect. Require
`CI` **and** an explicit `DEPLOY_DB_HOST` that matches the URL, set only in
the host's environment for that target.

## Where to wire it

Every script that can write schema or data: `db:migrate`, `db:deploy`,
`db:seed`, `db:reset`, `db:push`, data backfills, one-off scripts in
`scripts/`. Also wrap ORM CLIs agents tend to call directly by documenting
the script names in the repo's agent instructions (AGENTS.md/CLAUDE.md):
"use `pnpm db:*`, never `prisma ...` directly".

## Belt and braces

- Database-side: give developers and agents no production credentials at all;
  production migrations use a role only the deploy job has.
- Protected branch/database on the provider (no delete, no reset).
- `setup` fails if a local env file names a remote database (project-bootstrap).
- Preview builds skip migrations unless previews have their own database (release-flow).

## Testing the guard

```bash
DATABASE_URL=postgres://u:p@db.example.com/x <guard>     # must exit 1
DATABASE_URL=postgres://dev:dev@127.0.0.1/app <guard>    # must exit 0
VERCEL=1 VERCEL_ENV=production DATABASE_URL=postgres://u:p@db.example.com/x <guard>   # must exit 1
```
