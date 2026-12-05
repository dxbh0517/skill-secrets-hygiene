# Secret scanning

## Tools

| Tool | Strength | Command |
| --- | --- | --- |
| gitleaks | fast, many rules, pre-commit friendly | `gitleaks git --staged --redact` (hook), `gitleaks git --redact` (history), `gitleaks dir .` (files) |
| trufflehog | verifies some secrets against the provider (live or not) | `trufflehog git file://. --only-verified` |
| detect-secrets | baseline file workflow | `detect-secrets scan > .secrets.baseline` |
| Host push protection | GitHub secret scanning / push protection (free for public repos; check plan for private), GitLab secret detection | repository settings |

Always use redaction flags so reports and terminal output never contain the
value. Write reports to the scratch directory, not the repo.

## Triage

| Finding looks like | Action |
| --- | --- |
| live credential (provider key prefix, real host) | rotate now (rotation.md), then clean up |
| credential for a deleted account/service | note it; no rotation possible; remove from current files |
| test fixture (`sk_test_...`, obviously fake) | allow-list by fingerprint with a comment |
| example value in `.env.example` that looks real | treat as live until proven otherwise; rotate, replace with a placeholder |
| third-party history (vendored upstream code) | allow-list the path; not yours to rotate |
| literal mixed into CI config next to `secrets.*` | likely a real value pasted by mistake; rotate |

`.gitleaksignore` takes one fingerprint per line (`<commit>:<file>:<rule>:<line>`);
add a comment above each with the reason.

## History

Removing a secret from history (`git filter-repo`) is optional cleanup after
rotation, never instead of it. Forks, clones, caches and CI logs keep copies.
