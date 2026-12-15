# ClaimShield AI — REST API Documentation

Base URL (local): `http://127.0.0.1:5000/api`
Content type: `application/json` (file uploads use `multipart/form-data`)
Auth: `Authorization: Bearer <token>` on every endpoint marked **Auth**.

---

## 1. Response envelope

**Success**
```json
{ "success": true, "message": "OK", "data": { } }
```

**Error**
```json
{
  "success": false,
  "message": "Human readable explanation.",
  "error": { "code": "validation_error", "details": { } }
}
```

`data` is omitted only when there is nothing to return. Lists use:

```json
{
  "items": [ ],
  "page": 1,
  "per_page": 20,
  "total": 42,
  "pages": 3
}
```

### Status codes
`200` OK · `201` Created · `400` Bad request · `401` Unauthorized · `403` Forbidden ·
`404` Not found · `409` Conflict · `413` Too large · `422` Validation error ·
`500` Internal error.

---

## 2. System (public)

| Method | Path | Description |
|--------|------|-------------|
| GET | `/health` | Service + database health, fallback status |
| GET | `/config` | App config, statuses, document types, disclaimers |

**GET `/health`**
```json
{
  "success": true,
  "message": "OK",
  "data": {
    "status": "ok",
    "service": "ClaimShield AI API",
    "version": "1.0.0",
    "database": {
      "engine": "sqlite",
      "connected": true,
      "fallback_active": true,
      "error": null
    },
    "uploads_folder": "C:\\...\\backend\\uploads"
  }
}
```

---

## 3. Authentication

### POST `/register`
Body: `full_name`, `email`, `password` (required), `phone`, `city`, `state` (optional).
Password policy: ≥ 8 chars, upper, lower, digit and symbol.

```json
// 201
{ "success": true, "message": "Account created successfully.", "data": {
    "token": "eyJ...",
    "user": { "id": 1, "full_name": "Aarav Sharma", "email": "...", "role": "user" }
} }
```

| Error code | Meaning |
|-----------|---------|
| `validation_error` | Missing/invalid fields |
| `weak_password` | Password policy failures (details = list) |
| `email_exists` | Email already registered |

### POST `/login`
Body: `email`, `password`.
```json
{ "success": true, "message": "Signed in successfully.", "data": {
    "token": "eyJ...", "user": { }, "expires_in_hours": 72 } }
```
Failure: `401 invalid_credentials`.

### GET `/me` **Auth**
Returns `{ "user": { } }`.

### PUT `/profile` **Auth**
Editable fields: `full_name`, `phone`, `address`, `city`, `state`,
`theme_preference` (`dark|light|system`), `push_notifications`,
`email_notifications`.

### POST `/change-password` **Auth**
Body: `current_password`, `new_password`.
Codes: `invalid_password` (wrong current), `weak_password`, `validation_error`.

### POST `/forgot-password`
Body: `email`. Always returns a generic message. In `PASSWORD_RESET_DEBUG` mode it
also returns `reset_token` + `demo_note` so the flow is testable:
```json
{ "success": true, "data": {
    "message": "If this email is registered, a reset instruction has been generated.",
    "reset_token": "eyJ...",
    "demo_note": "Development mode: ..." } }
```

### POST `/reset-password`
Body: `reset_token`, `new_password`.
Codes: `token_expired`, `invalid_token`, `unknown_user`, `weak_password`.

### POST `/logout` **Auth**
Returns `{ "message": "Signed out successfully." }`. JWTs are stateless; the client
discards the token.

---

## 4. Vehicles

| Method | Path | Body (optional fields unless noted) |
|--------|------|--------------------------------------|
| GET | `/vehicles` | — |
| POST | `/vehicles` | `registration_number` (required), `make`, `model`, `vehicle_type`, `manufacture_year`, `color` |
| PUT | `/vehicles/{id}` | any of the above |
| DELETE | `/vehicles/{id}` | — |

Registration is normalised (upper-case, spaces removed). Duplicate per user →
`409 vehicle_exists`. Deleting a vehicle with claims → `409 vehicle_in_use`.

`GET /vehicles` → `{ "vehicles": [ { id, registration_number, make, model,
vehicle_type, manufacture_year, color, display_name, created_at } ] }`

---

## 5. Insurance policies

| Method | Path | Body |
|--------|------|------|
| GET | `/policies` | — |
| POST | `/policies` | `policy_number`, `start_date`, `end_date` (required); `vehicle_id`, `insurer_name`, `policy_type`, `coverage_amount`, `status`, `coverage_details` |
| PUT | `/policies/{id}` | editable fields |
| DELETE | `/policies/{id}` | — |

Dates use `YYYY-MM-DD`. `end_date` must be after `start_date`. `policy_number`
is globally unique → `409 policy_exists`. Deleting a policy linked to claims →
`409 policy_in_use`.

---

## 6. Claims

| Method | Path | Description |
|--------|------|-------------|
| GET | `/claims` | Paginated, filterable list |
| GET | `/claims/all` | Lightweight list (max 50) for pickers |
| POST | `/claims` | Create claim |
| GET | `/claims/{id}` | Full detail incl. AI results + timeline |
| PUT | `/claims/{id}` | Edit before AI assessment |
| DELETE | `/claims/{id}` | Withdraw (only `submitted`) |
| GET | `/claims/{id}/timeline` | Stage timeline + status history |
| GET | `/claims/meta` | Statuses, accident types, today's date |
| PATCH | `/claims/{id}/status` | **Admin** set status |
| POST | `/claims/{id}/review` | **Admin** approve/reject |
| POST | `/claims/{id}/demo-decision` | Demo approve/reject (clearly labelled) |

### GET `/claims`
Query params: `page` (default 1), `per_page` (default 20, max 100),
`status` (`all|pending|active|<status>`), `risk` (`low|medium|high|all`),
`search` (reference, registration, policy, location), `sort`
(`newest|oldest|cost_high`).

### POST `/claims`
```json
{
  "policy_number": "POL-2026-MH-77881",
  "vehicle_registration": "MH12AB1234",
  "accident_date": "2026-11-28",
  "accident_time": "18:40",
  "accident_location": "Western Express Highway, Mumbai",
  "accident_description": "Rear bumper dented in slow traffic near the flyover.",
  "accident_type": "collision",
  "vehicle_model": "Creta SX",
  "vehicle_type": "suv",
  "contact_phone": "+91 98765 43210",
  "contact_email": "demo@claimshield.ai",
  "vehicle_id": 1,
  "policy_id": 1
}
```
Required: `policy_number`, `vehicle_registration`, `accident_date`,
`accident_location`, `accident_description` (≥ 15 chars). `accident_type` must be
one of `collision, scrape, flood, fire, theft, vandalism, hail, other`.

### Claim statuses
`submitted → documents_verification → ai_assessment → evidence_verification →
under_review → approved | rejected`

### POST `/claims/{id}/demo-decision`
```json
{ "decision": "approved" }
```
Records a **simulated** officer decision with an explicit `DEMO MODE` note. Never
represents a real insurance outcome. Disabled when `AI_DEMO_MODE=false`.

---

## 7. Documents

| Method | Path | Description |
|--------|------|-------------|
| GET | `/claims/{id}/documents` | List + document type map |
| POST | `/claims/{id}/documents` | Upload (multipart) |
| POST | `/claims/{id}/documents/ocr-all` | Re-run OCR on all text docs |
| POST | `/documents/{id}/ocr` | Re-run OCR on one doc |
| GET | `/documents/{id}/file` | Authenticated file bytes |
| DELETE | `/documents/{id}` | Delete before review |
| GET | `/damage-assessments/{id}/image` | Authenticated damage image |

### POST `/claims/{id}/documents` (multipart)
Fields:
* `doc_type` — one of `rc, driving_licence, insurance_policy, damage_photo,
  supporting_evidence, fir, repair_invoice`
* `file` or `files[]` — 1–8 files, `png/jpg/jpeg/webp/pdf`, ≤ 20 MB each
* `run_ocr` — `true|false` (default `true`; ignored for `damage_photo`)

Response includes each document's `ocr_text`, `ocr_fields`, `readability_score`,
`verification_status` (`verified|needs_review|rejected|stored`) and `mode`
(`real|demo`).

> Document and damage image URLs require the bearer token. The Flutter client
> downloads bytes via these endpoints and renders them with `Image.memory`.

---

## 8. AI modules

| Method | Path | Description |
|--------|------|-------------|
| GET | `/ai/status` | Engine availability + active modes |
| GET | `/ai/labels` | Damage categories + severity levels |
| POST | `/claims/{id}/damage-analysis` | Multipart `images[]` / `image` (≤ 6) |
| POST | `/claims/{id}/evidence-check` | Run evidence-gap analysis |
| POST | `/claims/{id}/fraud-check` | Run fraud-risk review |
| POST | `/claims/{id}/policy-validation` | Validate policy on accident date |
| POST | `/claims/{id}/repair-estimate` | Generate repair estimate |
| POST | `/claims/{id}/pipeline` | Policy + evidence + fraud + repair |
| POST | `/assistant/chat` | Rule-based assistant |

### GET `/ai/status`
```json
{
  "ocr": { "engine": "Tesseract OCR", "available": true, "demo_fallback": true },
  "image_processing": { "engine": "OpenCV", "available": true },
  "damage_detection": {
    "mode": "heuristic_demo",
    "trained_model_present": false,
    "tensorflow_available": false,
    "detail": "No trained model available..."
  },
  "fraud_detection": { "mode": "hybrid", "sklearn_available": true },
  "assistant": { "engine": "Rule-based assistant", "external_llm": false },
  "demo_mode": "auto"
}
```

### Damage analysis response
```json
{ "success": true, "data": {
    "assessments": [ {
      "id": 4, "category": "dent", "confidence": 0.42,
      "severity": "moderate", "mode": "heuristic_demo",
      "engine": "OpenCV heuristic (demo)",
      "image_url": "/api/damage-assessments/4/image",
      "notes": "Heuristic demo — not a validated model."
    } ],
    "primary": { },
    "disclaimer": "AI damage detection is decision support..."
} }
```

### Evidence check response
```json
{ "success": true, "data": { "evidence": {
    "completeness": 78.0, "status": "partial",
    "checklist": [ { "key": "doc_rc", "label": "RC", "state": "complete" } ],
    "missing": [ "supporting evidence" ],
    "actions": [ "Attach a repair invoice or FIR if available." ],
    "mode": "rule_based"
} } }
```
`completeness` is **0–100**.

### Fraud check response
```json
{ "success": true, "data": { "fraud": {
    "risk_score": 48.0, "risk_level": "medium",
    "indicators": [ { "code": "late_reporting", "label": "Late reporting",
                      "severity": "medium", "points": 10 } ],
    "model_name": "IsolationForest (synthetic baseline, demo calibration)",
    "mode": "isolation_forest_synthetic_baseline",
    "recommendation": "Flag for manual review by a claims officer. This is not proof of fraud.",
    "features": { "previous_claims": 2, "days_to_report": 21 },
    "disclaimer": "..."
} } }
```
`risk_level`: `low` (<35) · `medium` (35–64) · `high` (≥65). **Never auto-rejects.**

### Policy validation response
```json
{ "success": true, "data": { "policy": {
    "status": "valid", "valid": true,
    "summary": "Policy POL-... was active on the accident date.",
    "checks": [ { "label": "Policy active", "passed": true } ],
    "deductible": 1000, "coverage_amount": 850000
} } }
```
`status`: `valid | invalid | expired | unverified`.

### Repair estimate response
```json
{ "success": true, "data": { "repair": {
    "currency": "INR",
    "line_items": [ { "category": "dent", "label": "Dent / panel",
                      "amount": 5360, "range_low": 4500, "range_high": 9000 } ],
    "subtotal": 16010, "labor_cost": 2881.8,
    "tax_amount": 3400.52, "total_amount": 22292.32,
    "disclaimer": "Indicative AI estimate only. Not an insurance settlement.",
    "mode": "configured_cost_table"
} } }
```

### Pipeline response
Runs policy → evidence → fraud → (repair when damage results exist), advances the
claim to `under_review`, and returns:
```json
{ "policy": { }, "evidence": { }, "fraud": { }, "repair": { } | null,
  "claim": { }, "disclaimer": "AI outputs support human review..." }
```
Requires at least one uploaded document (`422 documents_required`).

### Assistant chat
Body: `{ "message": "...", "claim_id": 12 }` (`claim_id` optional).
```json
{ "success": true, "data": {
    "reply": "Your claim CLM-... is under review...",
    "intent": "claim_status",
    "suggestions": ["What documents are missing?", "How is fraud risk scored?"],
    "mode": "rule_based",
    "disclaimer": "The in-app assistant is rule-based; no external LLM is used.",
    "reply_to": "Where is my claim?"
} }
```

---

## 9. Dashboard

| Method | Path | Returns |
|--------|------|---------|
| GET | `/dashboard` | `{ user, stats }` |
| GET | `/dashboard/stats` | `{ stats }` |

Stats shape:
```json
{ "total_claims": 3, "active_claims": 1, "approved_claims": 1,
  "rejected_claims": 0, "approval_rate": 100.0,
  "total_estimated_cost": 65492.32,
  "unread_notifications": 2,
  "by_status": { "submitted": 1, "under_review": 1, "approved": 1 } }
```

---

## 10. Notifications

| Method | Path | Description |
|--------|------|-------------|
| GET | `/notifications?page&per_page&unread=1` | Paginated + `unread_count` |
| GET | `/notifications/unread-count` | `{ "unread_count": 2 }` |
| PATCH | `/notifications/{id}/read` | Mark one read |
| PATCH | `/notifications/read-all` | Mark all read → `{ "updated": 5 }` |
| DELETE | `/notifications/{id}` | Delete one |
| DELETE | `/notifications` | Clear all |

---

## 11. Endpoint access matrix

| Group | Public | Auth | Admin |
|-------|:------:|:----:|:-----:|
| health / config | ✓ | | |
| register / login / forgot / reset | ✓ | | |
| me / profile / change-password / logout | | ✓ | |
| vehicles / policies (GET/POST/PUT/DELETE) | | ✓ | |
| claims (list/create/detail/update/delete/timeline/meta) | | ✓ | |
| claims status / review | | | ✓ |
| claims demo-decision | | ✓ | |
| documents upload/ocr/file/delete | | ✓ | |
| AI modules / pipeline / assistant | | ✓ | |
| dashboard / notifications | | ✓ | |

> Admin endpoints require a user whose `role` is `admin`. The seeded demo account
> is a normal user, so the app uses the clearly-labelled `demo-decision` flow.

---

## 12. Error code reference

| Code | HTTP | Meaning |
|------|------|---------|
| `validation_error` | 422 | Invalid/missing fields |
| `weak_password` | 422 | Password policy failure |
| `email_exists` | 409 | Email already registered |
| `invalid_credentials` | 401 | Wrong email/password |
| `invalid_password` | 401 | Wrong current password |
| `token_expired` / `invalid_token` | 401 | Reset-token problems |
| `forbidden` | 403 | Not the owner |
| `claim_not_found` / `document_not_found` | 404 | Missing resource |
| `claim_locked` | 409 | Action not allowed at this status |
| `vehicle_exists` / `policy_exists` | 409 | Duplicate |
| `vehicle_in_use` / `policy_in_use` | 409 | Linked records exist |
| `documents_required` | 422 | Pipeline before upload |
| `image_missing` / `file_missing` | 400 | No file attached |
| `file_too_large` | 413 | Exceeds `MAX_UPLOAD_MB` |
| `demo_disabled` | 403 | Demo decision turned off |
| `integrity_error` | 409 | Database unique/FK conflict |
| `internal_error` | 500 | Unexpected server error |
