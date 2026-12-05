"""scripts/guard_db.py: run before any migrate / seed / reset command.

    uv run python scripts/guard_db.py && uv run alembic upgrade head

Same policy as guard-db.ts: local hosts allowed; DEV_DB_HOSTS allowed; anything
else only when CI is set and DEPLOY_DB_HOST equals the hostname. Prints the
hostname only.
"""
import os
import sys
from urllib.parse import urlsplit

LOCAL = {"localhost", "127.0.0.1", "::1", "0.0.0.0", "host.docker.internal"}


def main() -> int:
    var = os.environ.get("DB_URL_VAR", "DATABASE_URL")
    raw = os.environ.get(var)
    if not raw:
        print(f"guard-db: {var} is not set.", file=sys.stderr)
        return 1
    if raw.startswith(("file:", "sqlite:", "sqlite+")):
        print("guard-db: ok (SQLite file)")
        return 0
    host = (urlsplit(raw).hostname or "").lower()
    if not host:
        print(f"guard-db: {var} has no host.", file=sys.stderr)
        return 1
    dev = {h.strip().lower() for h in os.environ.get("DEV_DB_HOSTS", "").split(",") if h.strip()}
    in_ci = os.environ.get("CI") in ("1", "true")
    if host in LOCAL or host.endswith(".localhost"):
        print(f"guard-db: ok (local {host})")
    elif host in dev:
        print(f"guard-db: ok (listed dev host {host})")
    elif in_ci and os.environ.get("DEPLOY_DB_HOST", "").lower() == host:
        print(f"guard-db: ok (deploy job for {host})")
    else:
        print(
            f"guard-db: refusing to run against {host}: not local and not a listed dev host. "
            "Remote databases are migrated by the deploy pipeline.",
            file=sys.stderr,
        )
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
