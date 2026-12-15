"""Train and persist the ClaimShield fraud-risk IsolationForest.

The backend (`app/services/fraud_service.py`) builds the same 8-feature vector at
inference time and maps the model's ``score_samples`` output into a 0-100 risk
score. This script produces a drop-in ``fraud_model.joblib``.

Feature order (must match the backend exactly):
    0 previous_claims
    1 days_to_report
    2 claims_last_90_days
    3 duplicate_flag
    4 documents_attached
    5 estimate_to_coverage_ratio
    6 accident_hour
    7 missing_evidence_items

Usage
-----
    python train_fraud_model.py
    python train_fraud_model.py --csv path/to/normal_claims.csv --output fraud_model.joblib

Requires scikit-learn + numpy (already in backend/requirements.txt).
"""
from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np

FEATURES = [
    "previous_claims",
    "days_to_report",
    "claims_last_90_days",
    "duplicate_flag",
    "documents_attached",
    "estimate_to_coverage_ratio",
    "accident_hour",
    "missing_evidence_items",
]


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Train the ClaimShield fraud-risk IsolationForest.")
    parser.add_argument(
        "--csv",
        default="",
        help="Optional CSV of normal claims with the 8 feature columns. "
        "If omitted, a synthetic baseline is generated.",
    )
    parser.add_argument("--contamination", type=float, default=0.08)
    parser.add_argument("--estimators", type=int, default=120)
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument(
        "--output",
        default=str(Path(__file__).resolve().parent / "fraud_model.joblib"),
    )
    return parser.parse_args()


def synthetic_baseline(samples: int = 500, seed: int = 42) -> np.ndarray:
    """Mirror fraud_service._synthetic_baseline so the model stays compatible."""
    rng = np.random.default_rng(seed)
    rows = []
    for _ in range(samples):
        rows.append(
            [
                rng.integers(0, 3),        # previous claims
                rng.integers(0, 21),       # days to report
                rng.integers(0, 5),        # claims last 90 days
                rng.integers(0, 3),        # duplicate descriptions
                rng.integers(3, 6),        # documents attached
                rng.uniform(0.0, 1.2),     # estimate / coverage ratio
                rng.integers(5, 22),       # accident hour
                rng.integers(0, 4),        # missing evidence items
            ]
        )
    return np.asarray(rows, dtype=float)


def load_csv(path: str) -> np.ndarray:
    import csv

    file = Path(path)
    if not file.exists():
        raise SystemExit(f"CSV not found: {file}")
    rows = []
    with file.open(newline="", encoding="utf-8-sig") as handle:
        reader = csv.DictReader(handle)
        missing = [name for name in FEATURES if name not in (reader.fieldnames or [])]
        if missing:
            raise SystemExit(f"CSV is missing columns: {', '.join(missing)}")
        for record in reader:
            rows.append([float(record[name]) for name in FEATURES])
    if not rows:
        raise SystemExit("CSV contains no data rows.")
    return np.asarray(rows, dtype=float)


def main() -> None:
    args = parse_args()

    from sklearn.ensemble import IsolationForest
    import joblib

    data = load_csv(args.csv) if args.csv else synthetic_baseline(seed=args.seed)
    print(f"Training on {len(data)} rows ({'CSV' if args.csv else 'synthetic baseline'}).")

    model = IsolationForest(
        n_estimators=args.estimators,
        contamination=args.contamination,
        random_state=args.seed,
    )
    model.fit(data)

    scores = model.score_samples(data)
    print(
        "score_samples: "
        f"min={scores.min():.3f} mean={scores.mean():.3f} max={scores.max():.3f}"
    )

    output = Path(args.output)
    output.parent.mkdir(parents=True, exist_ok=True)
    joblib.dump(model, output)
    print(f"Saved model: {output}")
    print("Restart the Flask API so it loads the persisted model.")


if __name__ == "__main__":
    main()
