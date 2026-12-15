# Fraud-Risk Model

A scikit-learn **IsolationForest** trained on a synthetic *normal-claim* baseline,
combined in the backend with transparent business rules. The result is a risk
flag for **human review**, never an accusation of fraud.

## Train

```bash
python train_fraud_model.py
```

Outputs `fraud_model.joblib` in this folder.

Optional — use your own normal-claims CSV:

```bash
python train_fraud_model.py --csv "C:/datasets/normal_claims.csv"
```

CSV columns (exact order/names):

| # | Column | Meaning |
|---|--------|---------|
| 1 | `previous_claims` | Other claims by the same user |
| 2 | `days_to_report` | Accident → submission delay (days) |
| 3 | `claims_last_90_days` | Claims in the last 90 days |
| 4 | `duplicate_flag` | 1 if the description duplicates another claim |
| 5 | `documents_attached` | Distinct document types uploaded |
| 6 | `estimate_to_coverage_ratio` | Repair estimate ÷ sum insured |
| 7 | `accident_hour` | Hour of day (0–23) |
| 8 | `missing_evidence_items` | Missing required evidence items |

## Backend integration

`backend/app/services/fraud_service.py`:

1. Builds the 8-feature vector from the real claim.
2. Loads `FRAUD_MODEL_PATH` if present, otherwise trains the synthetic baseline
   in memory.
3. Maps `score_samples` to a 0–100 risk score, blended with explainable rules
   (`0.62 * rules + 0.38 * model`).
4. Emits `risk_level` (`low < 35`, `medium 35–64`, `high ≥ 65`) and a list of
   human-readable indicators.

A persisted model is reported by `GET /api/ai/status` as
`mode: "isolation_forest_persisted"`.

## Responsible-AI notes

* The synthetic baseline is for demonstration/calibration only. Production must
  train on ethically-sourced historical claims with documented consent.
* A high score must **never** auto-reject a claim. The API and UI always present
  it as a review flag with a disclaimer.
* Rules can escalate but never silently down-rank a clear duplicate pattern.
