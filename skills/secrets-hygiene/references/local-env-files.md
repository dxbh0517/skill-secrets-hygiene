# Local env files: load order and traps

| Loader | Files and precedence (later wins unless noted) | Trap |
| --- | --- | --- |
| Next.js | `.env`, `.env.local`, `.env.<mode>`, `.env.<mode>.local`; real env vars win | `.env.local` is ignored in `test` mode |
| Vite / Astro | same family per mode; only prefixed vars reach client code | |
| dotenv (Node) | single file; does not override existing env by default | `override: true` flips it |
| mise `[env] _.file` | loaded into tasks and into the shell on `cd` (when activated) | values from the file can win over variables passed on the command line to a task; set overrides inside the task |
| direnv `.envrc` | exported on `cd` | every command an agent runs there inherits it |
| docker compose | `.env` next to the compose file for interpolation; `env_file:` for containers | the two are different files/purposes |
| pydantic-settings | `env_file` tuple, later files win; real env wins | |
| Prisma CLI | loads `.env` automatically (older versions); config file in newer versions | `.env.local` not read unless the config loads it |

## Rules

- Commit `.env.example` only; git-ignore `.env*` except examples.
- No production values in any local file, including "temporarily".
- Files like `.env.production`, `.env.bak`, `.env.old` on disk are findings:
  move the values to the source of truth (or delete if obsolete) and remove the file.
- Pulled env files are regenerated; never hand-edit them as the only copy.
- Permissions: `chmod 600` on local env files and key material.
