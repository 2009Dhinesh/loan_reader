"""Policy coverage validation - rule based, transparent and conservative.

The validator NEVER assumes coverage when the policy data is missing. A missing
policy produces an "unverified" result that requires manual review.
"""
from __future__ import annotations

from datetime import timedelta

from ..models import InsurancePolicy
from ..utils.time_utils import normalize_registration


def _check(key: str, label: str, state: str, detail: str) -> dict:
    return {"key": key, "label": label, "state": state, "detail": detail}


def validate_claim_policy(claim, policy: InsurancePolicy | None = None) -> dict:
    policy = policy or claim.policy
    if policy is None and claim.policy_number:
        policy = InsurancePolicy.query.filter_by(policy_number=claim.policy_number).first()

    checks = []
    missing_fields = []

    if not policy:
        checks.append(
            _check(
                "policy_exists",
                "Policy record found",
                "fail",
                "No stored policy matches this policy number. Coverage cannot be assumed.",
            )
        )
        for key, label in [
            ("policy_active", "Policy active on accident date"),
            ("vehicle_match", "Vehicle matches policy"),
            ("coverage_available", "Coverage amount available"),
        ]:
            checks.append(
                _check(key, label, "unknown", "Cannot be verified without a stored policy record.")
            )
        return {
            "status": "unverified",
            "valid": False,
            "checks": checks,
            "missing_fields": ["policy record", "policy start date", "policy end date", "coverage amount"],
            "summary": "Policy could not be verified. Manual review is required before any coverage decision.",
            "coverage_amount": None,
            "policy_number": claim.policy_number,
            "mode": "rule_based",
        }

    checks.append(
        _check("policy_exists", "Policy record found", "pass", f"Policy {policy.policy_number} found.")
    )

    for field in ["policy_number", "start_date", "end_date", "coverage_amount"]:
        if getattr(policy, field) in (None, ""):
            missing_fields.append(field.replace("_", " "))
    if not policy.policy_number:
        checks.append(_check("policy_number", "Policy number present", "fail", "Policy number is missing."))
    else:
        checks.append(
            _check("policy_number", "Policy number present", "pass", f"Policy {policy.policy_number}.")
        )

    if policy.user_id != claim.user_id:
        checks.append(
            _check("policy_owner", "Policy belongs to claimant", "fail", "This policy is registered to another user.")
        )
    else:
        checks.append(_check("policy_owner", "Policy belongs to claimant", "pass", "Policy ownership verified."))

    status_value = (policy.status or "").strip().lower()
    if not status_value:
        checks.append(_check("policy_active", "Policy status active", "unknown", "Policy status is not recorded."))
    elif status_value in {"active", "in force", "in-force", "renewed"}:
        checks.append(_check("policy_active", "Policy status active", "pass", f"Policy status is '{policy.status}'."))
    else:
        checks.append(
            _check(
                "policy_active",
                "Policy status active",
                "fail",
                f"Policy status is '{policy.status}'; cover is not active for this claim.",
            )
        )

    if policy.start_date and policy.end_date:
        accident = claim.accident_date
        within = policy.start_date <= accident <= policy.end_date
        checks.append(
            _check(
                "accident_within_period",
                "Accident within policy period",
                "pass" if within else "fail",
                f"Policy period {policy.start_date} to {policy.end_date}; accident on {accident}.",
            )
        )
        if accident and accident < policy.start_date:
            checks.append(
                _check(
                    "policy_inception",
                    "Policy active when loss occurred",
                    "fail",
                    f"Accident predates policy inception by {(policy.start_date - accident).days} day(s).",
                )
            )
    else:
        checks.append(
            _check(
                "accident_within_period",
                "Accident within policy period",
                "unknown",
                "Policy start/end dates are incomplete, so coverage cannot be confirmed.",
            )
        )

    policy_vehicle = normalize_registration(policy.vehicle.registration_number) if policy.vehicle else ""
    claim_vehicle = normalize_registration(claim.vehicle_registration)
    if policy_vehicle:
        matched = policy_vehicle == claim_vehicle
        checks.append(
            _check(
                "vehicle_match",
                "Vehicle matches policy",
                "pass" if matched else "fail",
                f"Policy vehicle {policy_vehicle}; claim vehicle {claim_vehicle}.",
            )
        )
    else:
        checks.append(
            _check(
                "vehicle_match",
                "Vehicle linked to policy",
                "unknown",
                "No vehicle is linked to the stored policy.",
            )
        )

    if policy.coverage_amount is not None and float(policy.coverage_amount) > 0:
        checks.append(
            _check(
                "coverage_available",
                "Coverage amount available",
                "pass",
                f"Sum insured {float(policy.coverage_amount):,.0f} {policy.policy_type or ''}".strip(),
            )
        )
    else:
        checks.append(
            _check(
                "coverage_available",
                "Coverage amount available",
                "unknown",
                "Coverage amount is missing or zero; do not assume coverage.",
            )
        )

    if policy.policy_type:
        checks.append(
            _check("policy_type", "Policy type recorded", "pass", f"Policy type: {policy.policy_type}.")
        )

    failures = [check for check in checks if check["state"] == "fail"]
    unknowns = [check for check in checks if check["state"] == "unknown"]
    if failures:
        status = "invalid"
        summary = "Policy validation found issues that require manual review."
    elif unknowns:
        status = "unverified"
        summary = "Some policy details are unavailable; coverage cannot be confirmed automatically."
    else:
        status = "valid"
        summary = "The policy record is valid for the reported accident date and vehicle."

    return {
        "status": status,
        "valid": status == "valid",
        "checks": checks,
        "missing_fields": missing_fields,
        "summary": summary,
        "coverage_amount": float(policy.coverage_amount) if policy.coverage_amount is not None else None,
        "deductible": float(policy.deductible) if policy.deductible is not None else 0.0,
        "policy_type": policy.policy_type,
        "insurer_name": policy.insurer_name,
        "policy_number": policy.policy_number,
        "policy_start": policy.start_date.isoformat() if policy.start_date else None,
        "policy_end": policy.end_date.isoformat() if policy.end_date else None,
        "mode": "rule_based",
    }
