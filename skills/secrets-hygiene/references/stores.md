# Where secrets live: options

| Store | Cost | Good for | Notes |
| --- | --- | --- | --- |
| Host env store (Vercel, Netlify, Cloudflare, Fly, Render) | included | runtime secrets per environment | sensitive/encrypted flags hide values from the dashboard; changes need a redeploy |
| Host shared/team variables | plan dependent | keys used by many projects | one place to rotate |
| Provider integrations (database, cache) | included | DB/cache credentials injected per environment | avoid copying their values into manual variables |
| Password manager (1Password, Bitwarden, KeePassXC) | free tiers exist | human-held secrets, signing keys, recovery codes; CLI for scripted sync | |
| sops + age, or git-crypt | free | encrypted secrets in the repo for small teams / self-hosting | key distribution is the hard part |
| Doppler, Infisical, Vault, cloud secret managers | free tiers vary | many services and environments, audit logs, rotation | another dependency; worth it with several people |
| CI secret store | included | deploy jobs only | prefer OIDC federation to static tokens |

Pick the smallest set that gives one home per secret. Two homes for the same
secret drift apart; if a sync is unavoidable, make it one-way and scripted.
