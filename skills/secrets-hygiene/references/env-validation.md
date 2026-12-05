# Env validation by framework

| Stack | Library | Build-time hook | Start-time hook |
| --- | --- | --- | --- |
| Next.js | zod / `@t3-oss/env-nextjs` | import the env module from `next.config.*` or a `prebuild` script | `instrumentation.ts` `register()` |
| Astro | `astro:env` schema or zod | built in (`astro:env` validates at build) | same |
| Vite SPA | zod on `import.meta.env` in a build plugin | `vite build` | n/a (client values are public; no secrets) |
| Node API (Nest, Express, Fastify, Hono) | zod / `envalid` / `@nestjs/config` + schema | `node -e "require('./dist/env')"` in the build | first import in `main` |
| Python | pydantic-settings | `python -c "import app.settings"` in build/CI | module import |
| Go | `envconfig`, `caarlos0/env` | a `-check-config` flag run in the release step | `main()` |
| Rust | `envy`, `figment`, `config` | same pattern | `main()` |

## Rules

- Build-time validation must read the **target** environment's values. On
  hosts that build per environment (most serverless hosts) the build already
  sees them. For container images built once and promoted, validate in the
  release step or at container start with a readiness probe that fails.
- Client-exposed variables (`NEXT_PUBLIC_*`, `VITE_*`, `PUBLIC_*`) are public.
  Validate that no secret-looking name carries such a prefix.
- Required = the app cannot serve a request without it. Integrations with a
  stub or mock fallback stay optional; a strict enum on a feature flag can turn
  a typo into a full outage.
- Before merging new validation, list each required variable per environment
  on the host (names only) and confirm presence; otherwise the validation is
  what breaks production.
- Error output: names and messages. Never `console.log(process.env)`.
