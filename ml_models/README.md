# ML Models — ClaimShield AI

Two optional models plug into the backend. The platform is **fully functional
without them**: when a model is absent, the API falls back to a clearly-labelled
heuristic or rule engine and the mobile app shows a `DEMO` / `HEURISTIC` badge.

| Folder | Engine | Output file | Backend consumer |
|--------|--------|-------------|------------------|
| `damage_detection/` | TensorFlow/Keras CNN (MobileNetV2 transfer learning) | `damage_model.keras` + `labels.json` | `app/services/damage_service.py` |
| `fraud_detection/` | scikit-learn IsolationForest | `fraud_model.joblib` | `app/services/fraud_service.py` |

> **Python version:** TensorFlow currently publishes wheels for Python ≤ 3.12.
> Use Python 3.11/3.12 to train and serve the damage model. The core Flask API
> and the fraud model run on Python 3.14.

---

## Damage detection

Expected dataset layout (one folder per class, images inside):

```
dataset/
├── scratch/
├── dent/
├── broken_glass/
├── bumper_damage/
└── other_damage/
```

Train:

```bash
python damage_detection/train_damage_model.py \
  --data-dir "C:/datasets/car-damage" \
  --epochs 15 \
  --batch-size 32
```

Outputs (in `damage_detection/` unless `--output-dir` is given):
* `damage_model.keras`
* `labels.json` — alphabetically sorted class names, matching the model's output
  order.

The backend reads `DAMAGE_MODEL_PATH` and `DAMAGE_LABELS_PATH` from `.env`
(defaults point at this folder).

See [`damage_detection/README.md`](damage_detection/README.md).

---

## Fraud-risk detection

The backend already trains an in-memory IsolationForest on a synthetic
"normal claim" baseline. To persist a model, run:

```bash
python fraud_detection/train_fraud_model.py
```

Outputs `fraud_detection/fraud_model.joblib`.

Optional — train on your own labelled/unlabelled claim features:

```bash
python fraud_detection/train_fraud_model.py --csv "C:/datasets/normal_claims.csv"
```

The CSV must have exactly these 8 columns, in this order:

| # | Feature | Description |
|---|---------|-------------|
| 1 | `previous_claims` | Other claims by the same user |
| 2 | `days_to_report` | Days between accident and submission |
| 3 | `claims_last_90_days` | Claims filed in the last 90 days |
| 4 | `duplicate_flag` | 1 if description duplicates another claim |
| 5 | `documents_attached` | Count of distinct document types |
| 6 | `estimate_to_coverage_ratio` | Repair estimate ÷ sum insured |
| 7 | `accident_hour` | Hour of day (0–23) |
| 8 | `missing_evidence_items` | Count of missing required items |

See [`fraud_detection/README.md`](fraud_detection/README.md).

---

## Responsible-AI notes

* These models are **decision support**, not insurance decisions.
* Fraud output is a **review flag**, never proof of fraud or an automatic rejection.
* The heuristic damage fallback is intentionally conservative and labelled in the
  API response (`mode: "heuristic_demo"`) and in the UI.
* Document any dataset licence and bias considerations in your project report.
