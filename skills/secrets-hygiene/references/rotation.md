# Rotating a secret

## Order (zero downtime)

1. **Scope**: which environments and services use it? (host env names,
   CI secrets, other apps, mobile builds, webhooks configured at providers).
2. **Create** the new credential. Prefer providers that allow two active keys
   at once.
3. **Store** it in the source of truth for each environment (non-production first).
4. **Redeploy** every consumer; env changes do not reach running deployments
   on most hosts until redeploy.
5. **Verify** the consumers use the new one (a request succeeds; provider
   dashboards often show last-used time per key).
6. **Revoke** the old credential.
7. **Verify** the old one fails (one request with it from a scratch shell, value
   read from a 0600 file, never pasted).
8. **Record**: what, when, why, where it was exposed.

Production steps (3–7 for production) need the user's go-ahead at each step.

## Per kind

| Kind | Notes |
| --- | --- |
| Database password | create a new role or reset password; pooled and direct URLs both change; integrations that inject credentials may rotate for you; check child branches/replicas |
| Cloud API keys (payments, email, AI) | most support multiple active keys; webhook signing secrets are separate and also rotate |
| OAuth client secret | update the auth config in every environment; old sessions usually survive |
| Session / auth signing secret | rotating logs everyone out unless the library supports a list of old secrets |
| Encryption key for stored data | **not a simple swap**: re-encrypt data with the new key (key versioning) before retiring the old one |
| Deploy tokens / CI tokens | replace in CI secret store; prefer OIDC to remove them |
| SSH / signing keys, mobile certificates | revoke at the issuer (Apple, Google, CA); update build service; old builds keep working |
| Tokens in a developer's CLI config | log out (`<cli> logout`), delete the credentials folder, revoke in the provider's token list |
