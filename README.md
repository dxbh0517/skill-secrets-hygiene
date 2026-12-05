# skill-secrets-hygiene

One home per secret, env validation, production guards for local tools, scanning and rotation.

Part of [dxbh-skills](https://github.com/dxbh0517/dxbh-skills). Browse all skills at
[skills.dxbh.dev](https://skills.dxbh.dev).

## What it does

Keep secrets and environment configuration safe across local machines, CI and hosts - one source of truth per environment, typed env validation at build and start, a guard that stops local tools and agents from migrating, seeding or resetting a production database, secret scanning of commits and history, and a rotation runbook after a leak. Never prints secret values; classifies by variable name and host instead.

Goal: each secret has one home, reaches only the environments that need it, is checked before the app ships, cannot be used from the wrong place by accident, and can be replaced in minutes.

## Install

```sh
# 1. skills CLI
npx skills add dxbh0517/skill-secrets-hygiene

# 2. hub installer
git clone https://github.com/dxbh0517/dxbh-skills && ./dxbh-skills/install.sh secrets-hygiene

# 3./4. manual: clone and symlink into your harness's skills folder
git clone https://github.com/dxbh0517/skill-secrets-hygiene
ln -s "$PWD/skill-secrets-hygiene/skills/secrets-hygiene" ~/.claude/skills/secrets-hygiene   # Claude Code
# or ~/.agents/skills/secrets-hygiene, ~/.cursor/skills/secrets-hygiene, ~/.codex/skills/secrets-hygiene
```

## Triggers

Use when the user says "rotate this key", "I committed a secret", "run gitleaks", ".env.production is on my disk", "add env validation", "stop me migrating prod from my laptop", "where should secrets live", "env vars are out of sync", "vercel env pull", or "the app crashed because a variable was missing".

Not for deciding which database each environment uses (environment-model) or release mechanics (release-flow).

Works alongside [quality-gates](https://skills.dxbh.dev/skills/quality-gates), [environment-model](https://skills.dxbh.dev/skills/environment-model), [workspace-cleanup](https://skills.dxbh.dev/skills/workspace-cleanup) if installed; it does not need them.

## Requirements

- `git`
- `sh`
- `gitleaks (optional)`
- Harnesses: Claude Code, Codex, Cursor, T3 Code.

## Privacy

The skill never prints secret values: it works with variable names, and values move from a 0600 temp file into the provider CLI. The database guards refuse any non-local database URL and do not echo it.

## Development

```sh
python3 tools/check_skill.py
bash tests/run.sh
```

## License

MIT
