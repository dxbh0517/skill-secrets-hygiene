// src/env.ts (or lib/env.ts): typed env validation with zod. Adapt the schema per app.
// Call validateEnv() in two places:
//   1. the build for the target environment (e.g. a `prebuild` script: `tsx -e "import('./src/env').then(m => m.validateEnv())"`),
//      so a missing production variable fails the deploy;
//   2. server start (Next.js: instrumentation.ts register()).
// Prints variable names and problems only, never values.
import { z } from "zod";

const optionalUrl = z.string().url().optional().or(z.literal(""));

const schema = z.object({
  NODE_ENV: z.enum(["development", "test", "production"]).default("development"),
  DATABASE_URL: z.string().url(),
  AUTH_SECRET: z.string().min(32, "must be at least 32 characters"),
  // Optional integrations: keep optional when the code has a fallback, or one bad value
  // in production takes the whole app down at boot.
  APP_URL: optionalUrl,
  REDIS_URL: optionalUrl,
  SMTP_URL: optionalUrl,
});

export type Env = z.infer<typeof schema>;

export function validateEnv(source: Record<string, string | undefined> = process.env): Env {
  const parsed = schema.safeParse(source);
  if (!parsed.success) {
    const issues = parsed.error.issues.map((i) => `  ${i.path.join(".")}: ${i.message}`);
    console.error(`Invalid environment variables:\n${issues.join("\n")}`);
    throw new Error("Invalid environment variables");
  }
  return parsed.data;
}
