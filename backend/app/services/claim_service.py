"""Claim orchestration and dashboard statistics."""
from __future__ import annotations

from datetime import date, datetime, timezone

from sqlalchemy import func

from ..extensions import db
from ..models import Claim, InsurancePolicy, Notification, RepairEstimate, User, Vehicle
from ..utils.responses import ApiError
from ..utils.time_utils import normalize_registration, parse_date, parse_time
from ..utils.validators import sanitize
from .notification_service import add_history, generate_claim_reference, notify

PENDING_STATUSES = [
    "submitted",
    "documents_verification",
    "ai_assessment",
    "evidence_verification",
    "under_review",
]


def _clean(value, max_length=500):
    return sanitize(value, max_length)


def create_claim(user: User, payload: dict) -> Claim:
    registration = normalize_registration(payload.get("vehicle_registration", ""))
    if not registration:
        raise ApiError("Vehicle registration number is required.", 422, "validation_error")
    if len(registration) < 4:
        raise ApiError("Vehicle registration number looks invalid.", 422, "validation_error")

    accident_date = parse_date(payload.get("accident_date"))
    if not accident_date:
        raise ApiError("A valid accident date (YYYY-MM-DD) is required.", 422, "validation_error")
    if accident_date > date.today():
        raise ApiError("Accident date cannot be in the future.", 422, "validation_error")

    policy_number = _clean(payload.get("policy_number"), 80)
    if not policy_number:
        raise ApiError("Policy number is required.", 422, "validation_error")

    vehicle = Vehicle.query.filter_by(user_id=user.id, registration_number=registration).first()
    if not vehicle:
        vehicle = Vehicle(
            user_id=user.id,
            registration_number=registration,
            make=_clean(payload.get("vehicle_make"), 80),
            model=_clean(payload.get("vehicle_model"), 80),
            vehicle_type=(_clean(payload.get("vehicle_type"), 40) or "car").lower(),
        )
        db.session.add(vehicle)
        db.session.flush()

    policy = InsurancePolicy.query.filter_by(policy_number=policy_number).first()
    if policy and policy.user_id != user.id:
        raise ApiError(
            "This policy number is registered to another account. Please check the number.",
            409,
            "policy_conflict",
        )
    if policy and not policy.vehicle_id:
        policy.vehicle_id = vehicle.id
    if policy and policy.vehicle_id != vehicle.id and policy.vehicle and policy.vehicle.registration_number != registration:
        # Do not block the claim; policy validation will flag the mismatch.
        pass

    claim = Claim(
        claim_reference=generate_claim_reference(),
        user_id=user.id,
        vehicle_id=vehicle.id,
        policy_id=policy.id if policy else None,
        policy_number=policy_number,
        vehicle_registration=registration,
        vehicle_model=_clean(payload.get("vehicle_model"), 120) or vehicle.model,
        vehicle_type=(_clean(payload.get("vehicle_type"), 40) or vehicle.vehicle_type or "car").lower(),
        accident_date=accident_date,
        accident_time=parse_time(payload.get("accident_time")),
        accident_location=_clean(payload.get("accident_location"), 255) or "",
        accident_description=_clean(payload.get("accident_description"), 4000) or "",
        accident_type=(_clean(payload.get("accident_type"), 40) or "collision").lower(),
        contact_phone=_clean(payload.get("contact_phone"), 30) or user.phone,
        contact_email=_clean(payload.get("contact_email"), 190) or user.email,
        status="submitted",
    )
    db.session.add(claim)
    db.session.flush()

    add_history(
        claim,
        "submitted",
        f"Claim {claim.claim_reference} submitted for vehicle {registration}.",
        actor=user.full_name,
    )
    notify(
        user.id,
        "Claim submitted successfully",
        f"{claim.claim_reference} has been created. Upload your documents to start verification.",
        "success",
        claim.id,
    )
    if not policy:
        notify(
            user.id,
            "Policy not found in records",
            "We could not match your policy number. Coverage will need manual verification.",
            "warning",
            claim.id,
        )
    db.session.commit()
    return claim


def dashboard_stats(user: User) -> dict:
    claims = Claim.query.filter_by(user_id=user.id).order_by(Claim.created_at.desc()).all()
    total = len(claims)
    counts = {status: 0 for status in PENDING_STATUSES + ["approved", "rejected"]}
    for claim in claims:
        counts[claim.status] = counts.get(claim.status, 0) + 1

    pending = sum(counts.get(status, 0) for status in PENDING_STATUSES)
    approved = counts.get("approved", 0)
    rejected = counts.get("rejected", 0)
    total_estimated = sum(
        float(claim.estimated_repair_cost)
        for claim in claims
        if claim.estimated_repair_cost is not None
    )
    unread = Notification.query.filter_by(user_id=user.id, is_read=False).count()
    high_risk = sum(1 for claim in claims if claim.risk_level == "high")

    # Monthly claim counts for the last 6 months (including empty months).
    now = datetime.now(timezone.utc)
    monthly = []
    for offset in range(5, -1, -1):
        year = now.year
        month = now.month - offset
        while month <= 0:
            month += 12
            year -= 1
        count = sum(
            1
            for claim in claims
            if claim.created_at
            and claim.created_at.year == year
            and claim.created_at.month == month
        )
        monthly.append({"month": f"{year}-{month:02d}", "count": count})

    recent = claims[:5]
    return {
        "total_claims": total,
        "pending_claims": pending,
        "approved_claims": approved,
        "rejected_claims": rejected,
        "under_review_claims": counts.get("under_review", 0),
        "high_risk_claims": high_risk,
        "total_estimated_cost": round(total_estimated, 2),
        "unread_notifications": unread,
        "approval_rate": round((approved / total) * 100, 1) if total else 0.0,
        "status_breakdown": counts,
        "monthly_claims": monthly,
        "recent_claims": [claim.to_dict() for claim in recent],
        "ai_insight": _ai_insight(claims),
    }


def _ai_insight(claims: list[Claim]) -> str:
    if not claims:
        return "Start your first claim and the AI assistant will guide you through the evidence checklist."
    incomplete = []
    for claim in claims:
        evidence = claim.latest_evidence
        if claim.status not in {"approved", "rejected"} and evidence and evidence.completeness < 80:
            incomplete.append(claim)
    if incomplete:
        claim = incomplete[0]
        return (
            f"{claim.claim_reference} is only {claim.latest_evidence.completeness:.0f}% evidence complete. "
            "Open the Evidence Gap Detector to see the missing items."
        )
    risky = [claim for claim in claims if claim.risk_level == "high"]
    if risky:
        return f"{len(risky)} claim(s) are flagged for manual risk review. This is not a fraud finding."
    if any(claim.status == "submitted" for claim in claims):
        return "A submitted claim is waiting for document upload. Tap Document Verification to continue."
    return "Your claims are progressing normally. Open a claim to see its live timeline."


def refresh_estimate_total(claim: Claim) -> None:
    estimate = (
        RepairEstimate.query.filter_by(claim_id=claim.id)
        .order_by(RepairEstimate.created_at.desc())
        .first()
    )
    if estimate:
        claim.estimated_repair_cost = estimate.total_amount
