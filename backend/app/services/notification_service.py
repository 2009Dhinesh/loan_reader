"""Notification and claim-status helpers."""
from __future__ import annotations

from ..extensions import db
from ..models import Claim, ClaimStatusHistory, Notification
from ..utils.constants import STATUS_LABELS
from ..utils.time_utils import utcnow


def notify(user_id: int, title: str, message: str, notif_type: str = "info", claim_id=None) -> Notification:
    item = Notification(
        user_id=user_id,
        claim_id=claim_id,
        title=title,
        message=message,
        type=notif_type,
    )
    db.session.add(item)
    return item


def add_history(claim: Claim, status: str, note: str, actor: str = "system") -> ClaimStatusHistory:
    entry = ClaimStatusHistory(claim_id=claim.id, status=status, note=note, actor=actor)
    db.session.add(entry)
    return entry


def set_claim_status(claim: Claim, status: str, note: str, actor: str = "system", notify_user: bool = True):
    claim.status = status
    if status in {"approved", "rejected"}:
        claim.decided_at = utcnow()
        claim.decided_by = actor
    add_history(claim, status, note, actor)
    if notify_user:
        label = STATUS_LABELS.get(status, status)
        titles = {
            "documents_verification": "Document verification started",
            "ai_assessment": "AI damage assessment started",
            "evidence_verification": "Evidence verification completed",
            "under_review": "Claim under review",
            "approved": "Claim approved",
            "rejected": "Claim decision available",
        }
        notify(
            claim.user_id,
            titles.get(status, f"Claim {label}"),
            f"{claim.claim_reference}: {note}",
            "success" if status == "approved" else ("warning" if status == "rejected" else "info"),
            claim.id,
        )
    return claim


def get_owned_claim(user, claim_id: int, allow_admin: bool = False) -> Claim:
    from ..utils.responses import ApiError

    claim = db.session.get(Claim, claim_id)
    if not claim:
        raise ApiError("Claim not found.", 404, "claim_not_found")
    if claim.user_id != user.id and not (allow_admin and user.role == "admin"):
        raise ApiError("You do not have access to this claim.", 403, "forbidden")
    return claim


def generate_claim_reference() -> str:
    today = utcnow().strftime("%Y%m%d")
    prefix = f"CLM-{today}-"
    last = (
        Claim.query.filter(Claim.claim_reference.like(f"{prefix}%"))
        .order_by(Claim.id.desc())
        .first()
    )
    sequence = 1
    if last:
        try:
            sequence = int(last.claim_reference.split("-")[-1]) + 1
        except (ValueError, IndexError):
            sequence = 1
    return f"{prefix}{sequence:04d}"
