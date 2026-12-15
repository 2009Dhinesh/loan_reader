# Deploy ClaimShield backend on Railway

## 1. Push code
Push the repo to GitHub (make sure `backend/.env` is NOT committed).

## 2. Create project
Railway -> New Project -> Deploy from GitHub repo -> select this repo.
Service Settings -> **Root Directory** = `backend` (Dockerfile + railway.json are picked up automatically).

## 3. Add MySQL
In the same project: New -> Database -> Add MySQL.

## 4. Add a volume (uploads)
Backend service -> Settings -> Volumes -> mount path `/data`.

## 5. Variables (backend service -> Variables)
```
DATABASE_URL=${{MySQL.MYSQL_URL}}
SECRET_KEY=<long random string>
JWT_SECRET=<another long random string>
UPLOAD_FOLDER=/data/uploads
ALLOW_SQLITE_FALLBACK=false
PASSWORD_RESET_DEBUG=false
AI_DEMO_MODE=auto
CORS_ORIGINS=*
```
Generate secrets: `python -c "import secrets; print(secrets.token_urlsafe(48))"`

## 6. Public URL
Settings -> Networking -> Generate Domain. Test:
`https://<your-app>.up.railway.app/api/health`

## 7. Seed demo data (optional, once)
`railway run python seed.py` (Railway CLI), or run it from the service shell.
Demo login: demo@claimshield.ai / Demo@1234

## 8. Flutter app
In app Settings screen set API address to
`https://<your-app>.up.railway.app/api`
(or change `defaultApiBase` in `frontend/lib/config/app_config.dart`).

## Notes
- Tables are auto-created on startup (`db.create_all()`).
- TensorFlow is not installed, so the damage model runs in labelled demo mode.
- `.env` is for local use only; Railway variables replace it.
