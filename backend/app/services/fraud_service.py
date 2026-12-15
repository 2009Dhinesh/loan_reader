"""Suspicious-claim risk scoring.

A hybrid of:
  * transparent business rules, and
  * an IsolationForest baseline trained on synthetic "normal" claim features
    (unless a persisted joblib model exists).

The result is a RISK FLAG for human review, never an accusation of fraud.
"""
from __future__ import annotations

import difflib
from datetime import timedelta
from pathlib import Path

from flask import current_app

from ..extensions import db
from ..models import Claim, RepairEstimate
from ..utils.time_utils import utcnow

_FRAUD_CACHE = {"loaded": False, "model": None, "error": None, "mode": None}


def _synthetic_baseline():
    import numpy as np

    rng = np.random.default_rng(42)
    samples = []
    for _ in range(500):
        samples.append(
            [
                rng.integers(0, 3),                 # previous claims
                rng.integers(0, 21),                # days to report
                rng.integers(0, 5),                 # claims last 90 days
                rng.integers(0, 3),                 # duplicate descriptions
                rng.integers(3, 6),                 # documents attached
                rng.uniform(0.0, 1.2),              # estimate / coverage ratio
                rng.integers(5, 22),                # accident hour
                rng.integers(0, 4),                 # missing evidence items
            ]
        )
    return np.asarray(samples, dtype=float)


def _load_model():
    if _FRAUD_CACHE["loaded"]:
        return _FRAUD_CACHE
    _FRAUD_CACHE["loaded"] = True
    try:
        import joblib

        path = Path(current_app.config["FRAUD_MODEL_PATH"])
        if path.exists():
            _FRAUD_CACHE["model"] = joblib.load(path)
            _FRAUD_CACHE["mode"] = "isolation_forest_persisted"
            return _FRAUD_CACHE
    except Exception as exc:  # pragma: no cover
        _FRAUD_CACHE["error"] = f"Persisted model could not be loaded: {exc}"

    try:
        from sklearn.ensemble import IsolationForest

        model = IsolationForest(n_estimators=120, contamination=0.08, random_state=42)
        model.fit(_synthetic_baseline())
        _FRAUD_CACHE["model"] = model
        _FRAUD_CACHE["mode"] = "isolation_forest_synthetic_baseline"
    except Exception as exc:  # pragma: no cover
        _FRAUD_CACHE["error"] = f"scikit-learn unavailable: {exc}"
        _FRAUD_CACHE["mode"] = "rules_only"
    return _FRAUD_CACHE


def _days_to_report(claim: Claim) -> int:
    submitted = claim.created_at.date() if claim.created_at else utcnow().date()
    return max(0, (submitted - claim.accident_date).days)


def _estimate_amount(claim: Claim) -> float:
    if claim.estimated_repair_cost:
        return float(claim.estimated_repair_cost)
    estimate = (
        RepairEstimate.query.filter_by(claim_id=claim.id)
        .order_by(RepairEstimate.created_at.desc())
        .first()
    )
    return float(estimate.total_amount) if estimate and estimate.total_amount else 0.0


def _indicator(code, label, detail, severity, points):
    return {"code": code, "label": label, "detail": detail, "severity": severity, "points": points}


def assess_claim(claim: Claim) -> dict:
    other_claims = (
        Claim.query.filter(Claim.user_id == claim.user_id, Claim.id != claim.id)
        .order_by(Claim.created_at.desc())
        .all()
    )
    all_same_vehicle = (
        Claim.query.filter(
            Claim.id != claim.id,
            Claim.vehicle_registration == claim.vehicle_registration,
        ).all()
    )
    indicators = []
    rule_points = 0.0

    days = _days_to_report(claim)
    if days > 14:
        points = 18 if days > 30 else 10
        rule_points += points
        indicators.append(
            _indicator(
                "late_reporting",
                "Late reporting",
                f"The claim was submitted {days} days after the accident.",
                "high" if days > 30 else "medium",
                points,
            )
        )

    claims_last_90 = [
        c for c in other_claims if c.created_at and (utcnow() - _aware(c.created_at)).days <= 90
    ]
    if len(claims_last_90) >= 2:
        rule_points += 15
        indicators.append(
            _indicator(
                "frequent_claims",
                "Repeated claim activity",
                f"{len(claims_last_90)} other claim(s) were filed in the last 90 days.",
                "medium",
                15,
            )
        )

    duplicate_similarity = 0.0
    duplicate_reference = None
    for other in other_claims:
        ratio = difflib.SequenceMatcher(
            None, (claim.accident_description or "").lower(), (other.accident_description or "").lower()
        ).ratio()
        if ratio > duplicate_similarity:
            duplicate_similarity = ratio
            duplicate_reference = other.claim_reference
    if duplicate_similarity >= 0.88:
        rule_points += 22
        indicators.append(
            _indicator(
                "duplicate_description",
                "Possible duplicate claim",
                f"Accident description is {duplicate_similarity:.0%} similar to claim {duplicate_reference}.",
                "high",
                22,
            )
        )

    if (
        claim.accident_date == utcnow().date()
        and claim.accident_time
        and (claim.accident_time.hour >= 23 or claim.accident_time.hour <= 4)
    ):
        rule_points += 8
        indicators.append(
            _indicator(
                "late_night_incident",
                "Late-night incident",
                "The accident occurred between 11 PM and 4 AM; this is a weak risk signal.",
                "low",
                8,
            )
        )

    if all_same_vehicle:
        rule_points += 8
        indicators.append(
            _indicator(
                "vehicle_claim_history",
                "Vehicle claim history",
                f"The same vehicle appears in {len(all_same_vehicle)} other claim(s).",
                "low",
                8,
            )
        )

    missing_docs = []
    for required in ["rc", "driving_licence", "insurance_policy", "damage_photo"]:
        if not any(doc.doc_type == required for doc in claim.documents):
            missing_docs.append(required)
    if len(missing_docs) >= 2:
        rule_points += 12
        indicators.append(
            _indicator(
                "missing_evidence",
                "Incomplete evidence",
                "Missing: " + ", ".join(missing_docs).replace("_", " ") + ". Incomplete files need manual review.",
                "medium",
                12,
            )
        )

    estimate = _estimate_amount(claim)
    coverage = float(claim.policy.coverage_amount) if claim.policy and claim.policy.coverage_amount else 0.0
    ratio = (estimate / coverage) if coverage else 0.0
    if ratio > 0.75:
        rule_points += 15
        indicators.append(
            _indicator(
                "high_claim_ratio",
                "High estimated cost",
                f"The indicative repair estimate is {ratio:.0%} of the sum insured.",
                "high",
                15,
            )
        )

    if claim.policy_validation:
        status = claim.policy_validation.get("status")
        if status in {"invalid", "unverified"}:
            rule_points += 12
            indicators.append(
                _indicator(
                    "policy_issue",
                    "Policy verification issue",
                    claim.policy_validation.get("summary", "Policy could not be fully verified."),
                    "medium",
                    12,
                )
            )

    evidence = claim.latest_evidence
    missing_count = len(evidence.missing) if evidence else len(missing_docs)
    features = [
        min(len(other_claims), 10),
        days,
        len(claims_last_90),
        1 if duplicate_similarity >= 0.88 else 0,
        len({doc.doc_type for doc in claim.documents}),
        round(ratio, 3),
        claim.accident_time.hour if claim.accident_time else 12,
        missing_count,
    ]
    model_score = 0.0
    cache = _load_model()
    if cache["model"] is not None:
        try:
            import numpy as np

            normalised = cache["model"].score_samples(np.asarray([features], dtype=float))[0]
            # score_samples is roughly -0.5..0.5; map to 0..100 inverse risk.
            model_score = max(0.0, min(100.0, (0.15 - normalised) * 160 + 30))
        except Exception as exc:  # pragma: no cover
            cache["error"] = f"Inference failed: {exc}"

    rule_score = min(100.0, rule_points)
    if cache["model"] is not None:
        risk_score = round(0.62 * rule_score + 0.38 * model_score, 1)
        mode = cache["mode"]
        model_name = "IsolationForest (synthetic baseline, demo calibration)"
    else:
        risk_score = round(rule_score, 1)
        mode = "rules_only"
        model_name = "Explainable rule engine"

    # Rules can strongly escalate but never silently down-rank a clear duplicate.
    if duplicate_similarity >= 0.88:
        risk_score = max(risk_score, 78.0)
    risk_score = round(min(100.0, risk_score), 1)
    risk_level = "low" if risk_score < 35 else "medium" if risk_score < 65 else "high"

    if not indicators:
        indicators.append(
            _indicator(
                "no_major_signals",
                "No major risk indicators",
                "No duplicate, late-reporting or high-value patterns were detected in the available data.",
                "low",
                0,
            )
        )

    return {
        "risk_score": risk_score,
        "risk_level": risk_level,
        "indicators": indicators,
        "model_name": model_name,
        "mode": mode,
        "features": {
            "previous_claims": len(other_claims),
            "days_to_report": days,
            "claims_last_90_days": len(claims_last_90),
            "description_similarity": round(duplicate_similarity, 3),
            "documents_attached": len({doc.doc_type for doc in claim.documents}),
            "estimate_to_coverage_ratio": round(ratio, 3),
            "missing_evidence_items": missing_count,
        },
        "disclaimer": (
            "This risk score flags a claim for human review. It is not proof of fraud and must "
            "never be used to automatically reject a customer."
        ),
    }


def _aware(value):
    from datetime import timezone

    if value.tzinfo is None:
        return value.replace(tzinfo=timezone.utc)
    return value
