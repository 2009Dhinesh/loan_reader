"""Claim CRUD, tracking and decision routes."""
from __future__ import annotations

from datetime import date

from flask import current_app, g, request
from sqlalchemy import or_

from ..extensions import db
from ..models import Claim
from ..services.claim_service import create_claim, refresh_estimate_total
from ..services.evidence_service import run_evidence_check
from ..services.notification_service import get_owned_claim, set_claim_status
from ..utils.constants import ACCIDENT_TYPES, CLAIM_STATUSES, STATUS_LABELS
from ..utils.responses import ApiError, created, ok
from ..utils.security import admin_required, auth_required
from ..utils.time_utils import parse_date
from ..utils.validators import sanitize
from .helpers import commit, json_body, paginated, pagination_args


def _filtered_query(user, include_all=False):
    query = Claim.query
    if not include_all:
        query = query.filter_by(user_id=user.id)
    status = request.args.get("status", "").strip().lower()
    if status and status != "all":
        if status in {"pending", "active"}:
            query = query.filter(Claim.status.notin_(["approved", "rejected"]))
        elif status in CLAIM_STATUSES:
            query = query.filter_by(status=status)
        else:
            raise ApiError("Unknown claim status filter.", 400, "invalid_filter")
    risk = request.args.get("risk", "").strip().lower()
    if risk and risk != "all":
        query = query.filter_by(risk_level=risk)
    search = request.args.get("search", "").strip()
    if search:
        like = f"%{search}%"
        query = query.filter(
            or_(
                Claim.claim_reference.ilike(like),
                Claim.vehicle_registration.ilike(like),
                Claim.policy_number.ilike(like),
                Claim.accident_location.ilike(like),
            )
        )
    sort = request.args.get("sort", "newest")
    if sort == "oldest":
        query = query.order_by(Claim.created_at.asc())
    elif sort == "cost_high":
        query = query.order_by(Claim.estimated_repair_cost.desc())
    else:
        query = query.order_by(Claim.created_at.desc())
    return query


def register_routes(bp):
    @bp.get("/claims")
    @auth_required
    def list_claims():
        page, per_page = pagination_args()
        query = _filtered_query(g.current_user)
        result = paginated(query, page, per_page, lambda claim: claim.to_dict())
        return ok(result)

    @bp.get("/claims/all")
    @auth_required
    def list_claims_simple():
        # Lightweight list used by claim selectors in the AI modules.
        claims = (
            Claim.query.filter_by(user_id=g.current_user.id)
            .order_by(Claim.created_at.desc())
            .limit(50)
            .all()
        )
        return ok({"claims": [claim.to_dict() for claim in claims]})

    @bp.post("/claims")
    @auth_required
    def submit_claim():
        payload = json_body()
        required = [
            "policy_number",
            "vehicle_registration",
            "accident_date",
            "accident_location",
            "accident_description",
        ]
        missing = [field for field in required if not payload.get(field)]
        if missing:
            raise ApiError(
                "Please complete all required claim fields.",
                422,
                "validation_error",
                {"missing": [field.replace("_", " ") for field in missing]},
            )
        if len(str(payload.get("accident_description", "")).strip()) < 15:
            raise ApiError(
                "Please provide a more detailed accident description (at least 15 characters).",
                422,
                "validation_error",
            )
        accident_type = sanitize(payload.get("accident_type"), 40).lower() or "collision"
        if accident_type not in ACCIDENT_TYPES:
            raise ApiError("Invalid accident type.", 422, "validation_error")
        claim = create_claim(g.current_user, payload)
        return created({"claim": claim.to_dict(include_details=True)}, "Claim submitted successfully.")

    @bp.get("/claims/<int:claim_id>")
    @auth_required
    def claim_detail(claim_id):
        claim = get_owned_claim(g.current_user, claim_id)
        return ok({"claim": claim.to_dict(include_details=True)})

    @bp.get("/claims/<int:claim_id>/timeline")
    @auth_required
    def claim_timeline(claim_id):
        claim = get_owned_claim(g.current_user, claim_id)
        return ok(
            {
                "claim_reference": claim.claim_reference,
                "status": claim.status,
                "status_label": STATUS_LABELS.get(claim.status),
                "progress_percent": claim.progress_percent,
                "timeline": claim.timeline(),
                "history": [item.to_dict() for item in claim.status_history],
            }
        )

    @bp.put("/claims/<int:claim_id>")
    @auth_required
    def update_claim(claim_id):
        claim = get_owned_claim(g.current_user, claim_id)
        if claim.status not in {"submitted", "documents_verification"}:
            raise ApiError(
                "Claim details can only be edited before AI assessment.", 409, "claim_locked"
            )
        payload = json_body()
        if "accident_location" in payload:
            claim.accident_location = sanitize(payload.get("accident_location"), 255) or claim.accident_location
        if "accident_description" in payload:
            description = sanitize(payload.get("accident_description"), 4000)
            if len(description) < 15:
                raise ApiError("Accident description is too short.", 422, "validation_error")
            claim.accident_description = description
        if "contact_phone" in payload:
            claim.contact_phone = sanitize(payload.get("contact_phone"), 30)
        if "contact_email" in payload:
            claim.contact_email = sanitize(payload.get("contact_email"), 190)
        if "accident_type" in payload:
            claim.accident_type = sanitize(payload.get("accident_type"), 40).lower()
        if "accident_date" in payload:
            parsed = parse_date(payload.get("accident_date"))
            if not parsed:
                raise ApiError("Invalid accident date.", 422, "validation_error")
            claim.accident_date = parsed
        commit()
        return ok({"claim": claim.to_dict(include_details=True)}, "Claim details updated.")

    @bp.delete("/claims/<int:claim_id>")
    @auth_required
    def delete_claim(claim_id):
        claim = get_owned_claim(g.current_user, claim_id)
        if claim.status not in {"submitted"}:
            raise ApiError("Only a newly submitted claim can be withdrawn.", 409, "claim_locked")
        db.session.delete(claim)
        commit()
        return ok(message="Claim withdrawn.")

    @bp.patch("/claims/<int:claim_id>/status")
    @admin_required
    def update_status(claim_id):
        claim = get_owned_claim(g.current_user, claim_id, allow_admin=True)
        payload = json_body()
        status = sanitize(payload.get("status"), 40).lower()
        note = sanitize(payload.get("note"), 1000) or "Status updated by claims officer."
        if status not in CLAIM_STATUSES:
            raise ApiError("Invalid claim status.", 422, "validation_error")
        set_claim_status(claim, status, note, actor=g.current_user.full_name)
        if status in {"approved", "rejected"}:
            claim.decision_notes = note
        commit()
        return ok({"claim": claim.to_dict(include_details=True)}, "Claim status updated.")

    @bp.post("/claims/<int:claim_id>/review")
    @admin_required
    def review_claim(claim_id):
        claim = get_owned_claim(g.current_user, claim_id, allow_admin=True)
        payload = json_body()
        decision = sanitize(payload.get("decision"), 20).lower()
        notes = sanitize(payload.get("notes"), 2000) or ""
        if decision not in {"approved", "rejected"}:
            raise ApiError("Decision must be 'approved' or 'rejected'.", 422, "validation_error")
        if not notes:
            raise ApiError("A decision note is required for the audit trail.", 422, "validation_error")
        set_claim_status(
            claim, decision, notes, actor=g.current_user.full_name, notify_user=True
        )
        claim.decision_notes = notes
        commit()
        return ok({"claim": claim.to_dict(include_details=True)}, f"Claim {decision}.")

    @bp.post("/claims/<int:claim_id>/demo-decision")
    @auth_required
    def demo_decision(claim_id):
        if (current_app.config.get("AI_DEMO_MODE") or "auto").lower() == "false":
            raise ApiError("Demo decision tool is disabled.", 403, "demo_disabled")
        claim = get_owned_claim(g.current_user, claim_id)
        payload = json_body()
        decision = sanitize(payload.get("decision"), 20).lower()
        if decision not in {"approved", "rejected"}:
            raise ApiError("Decision must be 'approved' or 'rejected'.", 422, "validation_error")
        note = (
            f"DEMO MODE: simulated officer decision '{decision}'. "
            "No real insurance decision was made."
        )
        set_claim_status(claim, decision, note, actor="Demo Review Officer")
        claim.decision_notes = note
        commit()
        return ok(
            {"claim": claim.to_dict(include_details=True)},
            "Demo decision recorded. This is a simulated review, not a real insurance decision.",
        )

    @bp.get("/claims/meta")
    @auth_required
    def claim_meta():
        return ok(
            {
                "statuses": [
                    {"value": key, "label": STATUS_LABELS[key]} for key in CLAIM_STATUSES
                ],
                "accident_types": ACCIDENT_TYPES,
                "today": date.today().isoformat(),
            }
        )
