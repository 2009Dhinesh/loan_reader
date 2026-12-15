# ClaimShield AI

**AI-powered motor insurance claim automation** — Flutter app + Flask REST API +
MySQL, with OCR, damage detection, evidence-gap analysis, fraud-risk review,
policy validation, repair estimation and a rule-based assistant.

![stack](https://img.shields.io/badge/Flutter-3.x-02569B) ![stack](https://img.shields.io/badge/Flask-3.x-000000) ![stack](https://img.shields.io/badge/MySQL-8-4479A1) ![stack](https://img.shields.io/badge/AI-TensorFlow%20%7C%20scikit--learn%20%7C%20Tesseract-FF6F00)

> Decision support only. The AI never issues a real insurance decision or accuses
> a customer of fraud; every demo/heuristic mode is clearly labelled.

---

## Quick start

```powershell
# 1) Backend
cd backend
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
copy .env.example .env
.\.venv\Scripts\python.exe seed.py
.\.venv\Scripts\python.exe run.py

# 2) Frontend (new terminal)
cd frontend
flutter pub get
flutter run
```

Demo account: **demo@claimshield.ai / Demo@1234**

Physical Android device: run `adb reverse tcp:5000 tcp:5000` before launching.

---

## Documentation

| Document | Contents |
|----------|----------|
| [`docs/README.md`](docs/README.md) | Architecture, features, data flow, AI transparency, security |
| [`docs/API_DOCUMENTATION.md`](docs/API_DOCUMENTATION.md) | Complete REST reference and error codes |
| [`docs/SETUP_GUIDE.md`](docs/SETUP_GUIDE.md) | Install, MySQL, device testing, APK build, troubleshooting |
| [`database/schema.sql`](database/schema.sql) | MySQL 8 DDL — 11 tables, FKs, constraints |
| [`ml_models/README.md`](ml_models/README.md) | Training the damage and fraud models |

---

## Project structure

```
frontend/    Flutter mobile app (Material 3, provider, http)
backend/     Flask API (JWT, SQLAlchemy, AI services, tests)
database/    MySQL schema
docs/        Documentation
ml_models/   Optional Keras damage model + IsolationForest fraud model
```

## Tests

```powershell
cd backend; .\.venv\Scripts\python.exe -m pytest tests -v
cd ..\frontend; flutter analyze; flutter test
```
