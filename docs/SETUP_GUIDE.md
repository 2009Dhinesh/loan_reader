# ClaimShield AI — Setup, Build & Device Testing Guide

This guide takes you from a clean machine to a running app on a physical Android
phone. Commands are shown for **Windows PowerShell** (the primary target) with
macOS/Linux equivalents noted.

---

## 1. Prerequisites

| Tool | Version | Notes |
|------|---------|-------|
| Python | 3.10 – 3.13 (3.14 OK for core API) | TensorFlow needs ≤ 3.12 |
| Flutter | 3.x stable | `flutter --version` |
| Android Studio | Latest | Android SDK + build-tools + JDK 17 |
| MySQL | 8.x | Optional for the SQLite demo, required for the MySQL deliverable |
| Tesseract OCR | 5.x | Optional; demo fallback is labelled |
| Git | Any | Optional |

Verify:

```powershell
python --version
flutter doctor -v
adb version
```

---

## 2. Backend setup

### 2.1 Create the virtual environment

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install --upgrade pip
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
```

macOS/Linux:
```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

### 2.2 Configure environment

```powershell
copy .env.example .env
notepad .env
```

Key values:
```ini
SECRET_KEY=replace-with-a-long-random-string
JWT_SECRET=replace-with-another-long-random-string
DB_ENGINE=mysql
MYSQL_HOST=127.0.0.1
MYSQL_PORT=3306
MYSQL_USER=root
MYSQL_PASSWORD=your_password
MYSQL_DATABASE=claimshield
ALLOW_SQLITE_FALLBACK=true
UPLOAD_FOLDER=               # blank = backend/uploads
AI_DEMO_MODE=auto            # auto | true | false
TESSERACT_CMD=C:\Program Files\Tesseract-OCR\tesseract.exe
```

> **No MySQL installed?** Leave `DB_ENGINE=mysql` and `ALLOW_SQLITE_FALLBACK=true`.
> The API tries MySQL, then transparently falls back to
> `backend/instance/claimshield.db`. Everything still works for the demo.

### 2.3 MySQL (recommended deliverable)

```powershell
mysql -u root -p < ..\database\schema.sql
```

Or create the database manually and let the app create tables:

```sql
CREATE DATABASE claimshield CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
```

The backend also runs `db.create_all()` on start-up, so tables are created
automatically if they do not exist.

### 2.4 Tesseract OCR (optional but recommended)

Install to the default path (`C:\Program Files\Tesseract-OCR`) and either add it
to `PATH` or set `TESSERACT_CMD` in `.env`. If it is missing, OCR runs in
clearly-labelled `demo` mode.

### 2.5 Seed the demo data

```powershell
.\.venv\Scripts\python.exe seed.py
```

Creates:
* User: `demo@claimshield.ai` / `Demo@1234`
* 2 vehicles, 2 policies, 3 claims (approved, under review, submitted) + notifications

### 2.6 Run the API

```powershell
.\.venv\Scripts\python.exe run.py
```

Default: `http://127.0.0.1:5000`. Check:

```powershell
curl http://127.0.0.1:5000/api/health
```

### 2.7 Run the tests

```powershell
.\.venv\Scripts\python.exe -m pytest tests -v
```

---

## 3. Frontend setup

```powershell
cd frontend
flutter pub get
flutter analyze
flutter test
```

### 3.1 API base URL

The app defaults to `http://127.0.0.1:5000/api` (physical device via `adb reverse`).
On an emulator use `http://10.0.2.2:5000/api`.

You can also change it at runtime: **Profile → Settings → Backend connection**.
The Settings screen can save and test the URL against `/health`.

> The Android manifest enables `usesCleartextTraffic="true"` so local HTTP works
> during development. Use HTTPS and remove that flag for a production release.

---

## 4. Run on a physical Android phone (recommended)

### 4.1 Enable developer options
1. Phone → Settings → About phone → tap **Build number** 7 times.
2. Settings → System → Developer options → enable **USB debugging**.
3. Connect by USB and accept the "Allow USB debugging" prompt.

### 4.2 Confirm the device

```powershell
adb devices
```

Example:
```
List of devices attached
ZA222M8LDN      device
```

### 4.3 Forward the backend port to the phone

```powershell
adb reverse tcp:5000 tcp:5000
```

Now the phone's `127.0.0.1:5000` reaches the PC's Flask server.

### 4.4 Launch

```powershell
flutter run -d ZA222M8LDN
```

### 4.5 Build and install an APK

```powershell
flutter build apk --debug
adb install -r build\app\outputs\flutter-apk\app-debug.apk
adb shell am start -n ai.claimshield.claimshield_ai/.MainActivity
```

Release (signed with debug keys by default — replace for store distribution):

```powershell
flutter build apk --release
```

### 4.6 Watch logs

```powershell
adb logcat -s flutter
```

### 4.7 Screenshots

```powershell
adb exec-out screencap -p > screenshot.png
```

---

## 5. First run walkthrough

1. Log in with **demo@claimshield.ai / Demo@1234** (or register a new account).
2. **Home** shows KPIs, the AI insight card and recent claims.
3. Tap **My Claims → a claim** to open its detail and timeline.
4. Use **AI Modules** (drawer) to run policy validation, OCR, damage detection,
   evidence-gap analysis, fraud review and repair estimate on a selected claim.
5. Upload documents from a claim's **Documents** section (camera, gallery or file).
6. Tap the raised **New Claim** button to submit a claim through the 3-step wizard.
7. **AI Assistant** answers questions using your real claim context.
8. **Profile → Settings** lets you change the API URL, test the backend, preview
   the light glass theme and view AI engine availability.

---

## 6. Optional: real ML models

### 6.1 Damage detection (TensorFlow)

Use Python 3.11 or 3.12 (TensorFlow does not publish Python 3.14 wheels yet).

```powershell
python -m pip install tensorflow
python ml_models\damage_detection\train_damage_model.py ^
  --data-dir path\to\dataset ^
  --epochs 15
```

Expected dataset layout:
```
dataset/
  scratch/*.jpg
  dent/*.jpg
  broken_glass/*.jpg
  bumper_damage/*.jpg
  other_damage/*.jpg
```

Outputs `ml_models/damage_detection/damage_model.keras` and `labels.json`. The API
loads them automatically; `GET /api/ai/status` will report `trained_model`.

### 6.2 Fraud model (scikit-learn)

```powershell
python ml_models\fraud_detection\train_fraud_model.py
```

Outputs `ml_models/fraud_detection/fraud_model.joblib`. The API uses the persisted
model if present, otherwise it trains the synthetic baseline in memory.

---

## 7. Troubleshooting

| Symptom | Fix |
|---------|-----|
| App shows "Could not reach the backend" | Ensure Flask is running; run `adb reverse tcp:5000 tcp:5000`; check the URL in Settings |
| Emulator cannot connect | Use `http://10.0.2.2:5000/api` instead of `127.0.0.1` |
| MySQL connection refused | Start MySQL service, verify `.env`, or allow SQLite fallback |
| `Access denied for user 'root'` | Set the correct `MYSQL_PASSWORD`; create the DB/user |
| OCR always "demo" | Install Tesseract and set `TESSERACT_CMD` or add it to PATH |
| Damage always "heuristic_demo" | Install TensorFlow (Python ≤ 3.12) and train/place the Keras model |
| Upload rejected | Check file type (`png/jpg/jpeg/webp/pdf`) and size (`MAX_UPLOAD_MB`) |
| `flutter analyze` issues | Run `flutter pub get`; ensure Flutter 3.x stable |
| APK won't install | Uninstall the old package or use `adb install -r` |

### Useful diagnostics

```powershell
# Backend
curl http://127.0.0.1:5000/api/health
.\.venv\Scripts\python.exe -m pytest tests -v

# Flutter
flutter doctor -v
flutter analyze
flutter devices
adb logcat -s flutter
```

---

## 8. Environment variables reference

| Variable | Default | Purpose |
|----------|---------|---------|
| `SECRET_KEY` | dev value | Flask session secret |
| `JWT_SECRET` | = SECRET_KEY | JWT signing key |
| `JWT_EXPIRES_HOURS` | 72 | Token lifetime |
| `DB_ENGINE` | `mysql` | `mysql` or `sqlite` |
| `MYSQL_HOST/PORT/USER/PASSWORD/DATABASE` | localhost/3306/root/''/claimshield | MySQL connection |
| `DATABASE_URL` | empty | Overrides all DB settings |
| `ALLOW_SQLITE_FALLBACK` | `true` | Fall back when MySQL is unreachable |
| `MAX_UPLOAD_MB` | 20 | Request size limit |
| `UPLOAD_FOLDER` | `backend/uploads` | Upload directory |
| `AI_DEMO_MODE` | `auto` | `auto`, `true`, `false` |
| `TESSERACT_CMD` | empty | Path to `tesseract.exe` |
| `DAMAGE_MODEL_PATH` | `ml_models/damage_detection/damage_model.keras` | Keras model |
| `FRAUD_MODEL_PATH` | `ml_models/fraud_detection/fraud_model.joblib` | IsolationForest |
| `REPAIR_COST_TABLE_PATH` | `backend/config/repair_costs.json` | Repair pricing |
| `CURRENCY` | `INR` | Currency code |
| `PASSWORD_RESET_DEBUG` | `true` | Return reset token in API (demo only) |
| `CORS_ORIGINS` | `*` | Allowed origins |

---

## 9. Production checklist

- [ ] Set strong `SECRET_KEY` / `JWT_SECRET`.
- [ ] Set `PASSWORD_RESET_DEBUG=false` and deliver reset links by email.
- [ ] Point the app at an **HTTPS** API and remove `usesCleartextTraffic`.
- [ ] Restrict `CORS_ORIGINS` to trusted domains.
- [ ] Use a dedicated MySQL user (not root) with least privilege.
- [ ] Store uploads on encrypted storage and back them up.
- [ ] Replace the debug signing key with a real release keystore.
- [ ] Train damage/fraud models on ethically-sourced, labelled data.
- [ ] Keep the human-in-the-loop review and non-accusatory fraud language.
