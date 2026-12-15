# ClaimShield AI — AI Motor Insurance Claim Automation

A final-year project that automates the motor-insurance claim journey end to end:
a **Flutter** mobile app, a **Flask REST API**, a **MySQL** database, and six
transparent AI/decision-support modules (OCR, damage detection, evidence gap
analysis, fraud-risk review, policy validation and repair estimation).

> **Design principle:** the AI supports a human claims officer. It never issues a
> real insurance decision, never accuses a customer of fraud, and clearly labels
> every result that runs in a demo or heuristic mode.

---

## 1. What the app does

| Area | Capability |
|------|-----------|
| Authentication | Register, login, JWT sessions, forgot/reset password, change password |
| Garage | Add/edit/remove vehicles and insurance policies |
| Claims | 3-step new-claim wizard, document upload, live status timeline, withdraw |
| Documents | Real Tesseract OCR, field extraction, readability verification, secure previews |
| AI modules | Damage detection, evidence-gap analysis, fraud-risk review, policy validation, repair estimate, full pipeline |
| Assistant | Context-aware rule-based chat that answers from the user's real claim data |
| Dashboard | KPIs, claims-by-status chart, AI insight card, recent claims, quick actions |
| Notifications | Unread badge, mark read/all, swipe-delete, deep-link to claim |
| Profile & settings | Edit profile, ultra-light glass theme, API base URL, AI engine status, help/about |

### Screens
Splash → onboarding → login/register → **Home** (dashboard), **My Claims**,
raised **New Claim** button, **AI Assistant**, **Profile**, plus a side drawer to
Garage, Policies, AI Modules, Notifications, Settings, Help and About.

### UI design system
The app uses one deliberately light **ultra-light glassmorphism** theme
(`#F4F9FF` background, `#398BFA` primary, `#142B50` text) with real
`BackdropFilter` blur, rounded 20–28 px glass cards, soft shadows and
Poppins/Inter typography. Shared tokens and widgets live in
`frontend/lib/theme/` and `frontend/lib/widgets/` (glass card, premium
scaffold, floating bottom nav, badges, animations), so every screen stays
consistent. Dark mode is intentionally disabled in this release; the
`theme_preference` API field and `AppSession.setThemeMode` remain available for
forward compatibility.

---

## 2. Technology stack

| Layer | Technology |
|-------|-----------|
| Mobile | Flutter 3.x / Dart, Material 3, `provider`, `http`, `shared_preferences`, `fl_chart` |
| Backend | Python 3.10–3.13 (3.14 works for the core API), Flask 3, Flask-SQLAlchemy 3, PyJWT, Flask-CORS |
| Database | MySQL 8 (InnoDB, utf8mb4) with an automatic SQLite fallback for offline demos |
| OCR | Tesseract 5 + OpenCV/Pillow preprocessing, `pypdf` for PDFs |
| Damage AI | TensorFlow/Keras model (optional) + transparent OpenCV heuristic demo |
| Fraud AI | scikit-learn IsolationForest on a synthetic normal-claim baseline + explainable rules |
| Policy / Evidence / Repair / Assistant | Deterministic rule engines (fully explainable) |

---

## 3. Repository layout

```
Default Project/
├── backend/                 Flask REST API
│   ├── app/
│   │   ├── models/          SQLAlchemy models (11 tables)
│   │   ├── routes/          auth, vehicles, claims, documents, ai, notifications, dashboard, system
│   │   ├── services/        OCR, damage, evidence, fraud, policy, repair, assistant, claim, notification
│   │   ├── utils/           security (JWT), validators, files, responses, constants
│   │   ├── config.py        environment-driven configuration + MySQL→SQLite fallback
│   │   └── __init__.py      app factory, CORS, error handlers, db.create_all()
│   ├── config/              repair_costs.json (editable cost table)
│   ├── tests/               pytest integration tests
│   ├── requirements.txt
│   ├── seed.py              demo account + vehicles/policies/claims
│   └── run.py               development server
├── database/
│   └── schema.sql           authoritative MySQL 8 DDL (11 tables)
├── docs/
│   ├── README.md            this document
│   ├── API_DOCUMENTATION.md complete REST reference
│   └── SETUP_GUIDE.md       step-by-step setup, build and device testing
├── frontend/                Flutter application (claimshield_ai)
└── ml_models/
    ├── damage_detection/    Keras training script + labels + README
    └── fraud_detection/     IsolationForest training script + README
```

---

## 4. How a claim flows

```
Submit claim
   │
   ▼
Upload documents ──► OCR + field verification (Tesseract, or labelled demo)
   │
   ▼
Damage photos ─────► Damage detector (Keras model, or labelled OpenCV heuristic)
   │
   ▼
AI pipeline ───────► Policy validation
                     Evidence-gap analysis
                     Fraud-risk scoring (flag for review only)
                     Repair estimate (configured cost table)
   │
   ▼
Under review ──────► Officer decision (real API for admins, or clearly-labelled demo trigger)
```

Every stage writes a `claim_status_history` row and a notification, so the
mobile timeline is always backed by real database state.

---

## 5. AI modules and their transparency contract

| Module | Real engine | Fallback | `mode` value(s) |
|--------|-------------|----------|-----------------|
| OCR | Tesseract + OpenCV/Pillow | Clearly-labelled sample extraction | `real` / `demo` |
| Damage | Keras CNN on 224×224 image | OpenCV edge/colour heuristic | `trained_model` / `heuristic_demo` |
| Fraud | IsolationForest + rules | Rules only | `isolation_forest_*` / `rules_only` |
| Policy | Rule engine over stored policy + accident date | — | `rule_based` |
| Evidence | Weighted checklist over documents + fields | — | `rule_based` |
| Repair | Configured cost table + damage severity | — | `configured_cost_table` |
| Assistant | Rule-based intent matching on real claim data | — | `rule_based` |

* `GET /api/ai/status` reports exactly which engines are available on the server.
* The app shows a `DEMO`/`HEURISTIC` badge whenever a non-production mode is used.
* Fraud output is a **review flag**, never an accusation, and can never auto-reject.

---

## 6. Security & data handling

* Passwords hashed with **Werkzeug PBKDF2**; never stored or logged in plain text.
* Stateless **JWT** bearer tokens with configurable expiry (default 72 h).
* Ownership checks on every claim, document, vehicle, policy and notification.
* Uploaded files validated by extension/MIME, stored outside the web root with
  random names, and served only through authenticated endpoints.
* Request size limits (`MAX_UPLOAD_MB`, default 20 MB), max 8 files per upload.
* SQLAlchemy parameterised queries; consistent JSON error envelopes.
* Password-reset tokens are returned only in `PASSWORD_RESET_DEBUG` mode for the
  academic demo; production must email them and disable the flag.

---

## 7. Database (11 tables)

`users`, `vehicles`, `insurance_policies`, `claims`, `claim_documents`,
`damage_assessments`, `evidence_checks`, `fraud_assessments`,
`repair_estimates`, `claim_status_history`, `notifications`.

Full DDL with foreign keys, unique keys, indexes and CHECK constraints is in
[`database/schema.sql`](../database/schema.sql). The Flask app creates the same
schema automatically on first run.

---

## 8. Quick start

```powershell
# Backend
cd backend
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
copy .env.example .env        # edit MySQL credentials if you have MySQL
.\.venv\Scripts\python.exe seed.py
.\.venv\Scripts\python.exe run.py

# Frontend (separate terminal)
cd frontend
flutter pub get
flutter run
```

Demo account: **demo@claimshield.ai / Demo@1234**

See [`SETUP_GUIDE.md`](SETUP_GUIDE.md) for MySQL installation, Android device
setup (`adb reverse`), APK building and troubleshooting.

---

## 9. Testing

```powershell
cd backend
.\.venv\Scripts\python.exe -m pytest tests -v

cd ..\frontend
flutter analyze
flutter test
```

The backend suite exercises registration, login, claims, uploads, OCR, damage
analysis, the AI pipeline, notifications and access control end to end.

---

## 10. Known limitations (documented honestly)

* **MySQL is the intended database**, but if no server is reachable the API falls
  back to SQLite so a demo machine is never blocked. Set
  `ALLOW_SQLITE_FALLBACK=false` for a hard failure.
* **TensorFlow has no wheels for Python 3.14.** The damage model is optional; on
  Python 3.14 the app transparently uses the labelled heuristic demo. Use Python
  3.11/3.12 to train and serve the Keras model.
* The bundled fraud model is calibrated on a **synthetic normal-claim
  distribution** for demonstration. A production system must be trained on
  labelled, ethically-sourced historical claims.
* The assistant is intentionally **rule-based** (no external LLM), so answers are
  reproducible and explainable.
* The password-reset flow exposes a token in debug mode only; wire up email for
  production.

---

## 11. Academic notes

This project demonstrates full-stack engineering, applied ML integration, secure
API design, responsive mobile UX, and responsible-AI practice (transparency
labels, human-in-the-loop decisions, and non-accusatory risk flagging).
