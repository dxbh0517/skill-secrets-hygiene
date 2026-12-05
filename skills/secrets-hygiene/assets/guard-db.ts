// scripts/guard-db.ts: run before any migrate / seed / reset / push command.
//   "db:migrate": "tsx scripts/guard-db.ts && prisma migrate dev"
//
// Allow-list, not deny-list:
//   - local hosts are always allowed;
//   - hosts listed in DEV_DB_HOSTS (comma-separated, e.g. a personal dev branch) are allowed;
//   - any other host is refused, unless this is a deploy job (CI set) AND
//     DEPLOY_DB_HOST equals the hostname (set DEPLOY_DB_HOST only in the host's
//     environment for that deployment target, never in a local file).
// Prints the hostname only, never credentials. Variable name: DB_URL_VAR (default DATABASE_URL).
const varName = process.env.DB_URL_VAR ?? "DATABASE_URL";
const raw = process.env[varName];
const fail = (msg: string): never => {
  console.error(`guard-db: ${msg}`);
  process.exit(1);
};
if (!raw) fail(`${varName} is not set.`);

if (/^(file|sqlite):/.test(raw as string)) {
  console.log("guard-db: ok (SQLite file)");
  process.exit(0);
}
let host = "";
try {
  host = new URL(raw as string).hostname.toLowerCase().replace(/^\[|\]$/g, "");
} catch {
  fail(`${varName} is not a valid URL.`);
}
if (!host) fail(`${varName} has no host.`);

const LOCAL = new Set(["localhost", "127.0.0.1", "::1", "0.0.0.0", "host.docker.internal"]);
const list = (v?: string) => (v ?? "").split(",").map((s) => s.trim().toLowerCase()).filter(Boolean);
const inCI = process.env.CI === "1" || process.env.CI === "true";

if (LOCAL.has(host) || host.endsWith(".localhost")) {
  console.log(`guard-db: ok (local ${host})`);
} else if (list(process.env.DEV_DB_HOSTS).includes(host)) {
  console.log(`guard-db: ok (listed dev host ${host})`);
} else if (inCI && process.env.DEPLOY_DB_HOST?.toLowerCase() === host) {
  console.log(`guard-db: ok (deploy job for ${host})`);
} else {
  fail(
    `refusing to run against ${host}: it is not local and not a listed dev host. ` +
      "Remote databases are migrated by the deploy pipeline, not from this machine.",
  );
}
