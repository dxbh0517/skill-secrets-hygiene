---
name: secrets-hygiene
description: Keep secrets and environment configuration safe across local machines, CI and hosts - one source of truth per environment, typed env validation at build and start, a guard that stops local tools and agents from migrating, seeding or resetting a production database, secret scanning of commits and history, and a rotation runbook after a leak. Never prints secret values; classifies by variable name and host instead. Use when the user says "rotate this key", "I committed a secret", "run gitleaks", ".env.production is on my disk", "add env validation", "stop me migrating prod from my laptop", "where should secrets live", "env vars are out of sync", "vercel env pull", or "the app crashed because a variable was missing". Not for deciding which database each environment uses (environment-model) or release mechanics (release-flow).
---

# Secrets hygiene

Goal: each secret has one home, reaches only the environments that need it,
is checked before the app ships, cannot be used from the wrong place by
accident, and can be replaced in minutes.

## Ground rules for the agent

- Never print, log, echo, paste into chat, or write into reports any secret
  value, connection string with a password, or token. Refer to variables by
  name and to databases by provider class or hostname only.
- Do not decrypt or read back sensitive host variables unless the task needs
  the value; compare names, targets and timestamps instead.
- When a value must move (rotation, new environment), pass it through a
  0600 file in a private temp directory or the provider's CLI prompt, then
  delete the file. Never put it on a command line (shell history, process list).
- Changing a production-scoped secret or variable needs the user's explicit
  go-ahead for that variable, plus the redeploy plan.

## Workflow

### 1. Inventory (read-only)

```bash
sh <this skill>/scripts/detect-stack.sh [project-dir]   # env files, provider classes, warnings
gitleaks git --redact --no-banner --report-path <scratch>/gitleaks.json   # full history
gitleaks dir --redact --no-banner .                      # working tree, incl. untracked
```

Also list, by name only: host environment variables and which environments
each applies to, CI secrets, and secret-looking files outside repos
(`*.p12`, `*.key`, `*.pem`, `*.mobileprovision`, `.env.production`,
`.env.bak`, cloud credential folders). Record file paths and permissions,
not contents.

### 2. Decide the source of truth

Read [references/stores.md](references/stores.md). Typical shape:

| Secret kind | Source of truth | Reaches |
| --- | --- | --- |
| Runtime app secrets | the host's env store, per environment | the deployed app |
| Database / cache credentials | the provider integration that injects them per environment, or the host's env store | the deployed app |
| Local development | `.env.example` (committed, no secrets) → generated `.env.local` with local/sandbox values | the developer's machine |
| CI | nothing, ideally; deploy jobs use OIDC or one scoped token | the one job that needs it |
| Signing keys, store credentials, recovery codes | password manager / build service secret store | release builds |

Shared keys used by many projects: the host's shared/team variables if it has
them, else the password manager plus a sync script. Prefer OIDC and
platform-issued tokens over static API keys where the provider supports them.

### 3. Local env files

- Only local and sandbox values. A production URL or live key in a local env
  file is a finding, even if it "only reads". Tools that auto-load env files
  (mise, direnv, dotenv in scripts) hand those values to every command an
  agent runs in that folder.
- Pulling env from a host into a local file (for example
  `vercel env pull`) brings whatever is scoped to Development. Make sure that
  scope holds no production credentials, and note that such pulls also write
  host system variables (like `VERCEL_ENV`) that can fool naive guards.
- Load-order and precedence pitfalls per tool: [references/local-env-files.md](references/local-env-files.md).

### 4. Guard production from local tools

Add a guard that runs before every migrate, seed, reset or "push" command.
Design: **allow-list local hosts; refuse everything else unless the process
is a real deploy job for that exact host.** A deny-list of production hosts
kept in someone's shell profile fails open on a new machine or agent shell.

Templates: [assets/guard-db.ts](assets/guard-db.ts),
[assets/guard_db.py](assets/guard_db.py), [assets/guard-db.sh](assets/guard-db.sh).
Wire it in: `"db:migrate": "tsx scripts/guard-db.ts && prisma migrate dev"`.
Details and the escape hatch for real deploys: [references/guards.md](references/guards.md).

### 5. Validate env at build and at start

A schema (zod/valibot, `@t3-oss/env-*`, pydantic-settings, envconfig) that:
- runs **during the build for the target environment**, so a missing
  production variable fails the deploy instead of the first request;
- runs again at server start;
- requires only what the app cannot run without; optional integrations stay
  optional when the code has a fallback (otherwise one unexpected value takes
  the whole site down);
- prints variable names and problems, never values.

Templates: [assets/env.ts](assets/env.ts), [assets/settings.py](assets/settings.py).
Framework notes: [references/env-validation.md](references/env-validation.md).
Before shipping, confirm every required variable exists in every target
environment (compare name lists on the host); otherwise the new validation
itself causes the outage.

### 6. Scanning

Pre-commit scan of staged changes (quality-gates installs it), plus a
one-off history scan per repo. Triage each finding into: real and live →
rotate now; real and dead → note; test fixture or false positive →
allow-list by fingerprint in `.gitleaksignore` with a reason. Details:
[references/scanning.md](references/scanning.md).

### 7. Rotation after exposure

[references/rotation.md](references/rotation.md) has the order and
per-provider notes. Short form: create the new credential → put it in the
source of truth for each environment → redeploy consumers → verify they use
it → revoke the old one → verify the old one fails → record. Rewriting git
history does not un-leak a pushed secret; rotation does.

### 8. Verify

- [ ] `detect-stack.sh` shows no remote-host or production-file warnings, or each remaining one is accepted by the user in writing.
- [ ] Guard refuses a fake remote URL locally (`DATABASE_URL=postgres://u:p@db.example.com/x pnpm db:migrate` exits non-zero) and allows the local one.
- [ ] A build with a required variable removed fails (try in a preview).
- [ ] Secret scan passes on HEAD; history findings are triaged.
- [ ] Each rotated credential: old one rejected, new one live.

## Hand-offs

Hooks that run the scanner: **quality-gates**. Moving loose key files into a
password manager and cleaning disks: **workspace-cleanup** (never deletes
secrets itself). Environment separation: **environment-model**.
