# Deploy ClaimShield backend on Render (free)

Render free web services have no persistent disk and sleep after ~15 min idle
(first request after sleep takes ~30-60 s). Uploaded files are lost on redeploy/restart.
The database must therefore be EXTERNAL so data survives.

## 1. Free MySQL (pick one)
**TiDB Cloud Serverless** (MySQL compatible, free): tidbcloud.com -> Create cluster -> Connect -> General.
Build the URL:
`mysql+pymysql://USER:PASSWORD@HOST:4000/DBNAME?ssl_ca=/etc/ssl/certs/ca-certificates.crt`
(create the database first, e.g. `claimshield`).

**Aiven MySQL free** works too: use `mysql+pymysql://USER:PASS@HOST:PORT/defaultdb?ssl_ca=/etc/ssl/certs/ca-certificates.crt`

## 2. Deploy
Render dashboard -> New -> Blueprint -> connect GitHub repo `loan_reader`
(`render.yaml` at repo root is detected). When asked, paste `DATABASE_URL`.

## 3. Verify
`https://claimshield-api.onrender.com/api/health`
Demo login (auto-seeded): demo@claimshield.ai / Demo@1234
After first successful start, set `SEED_DEMO=false` (optional; seeding is idempotent).

## 4. Flutter app
Settings screen -> API address: `https://claimshield-api.onrender.com/api`
