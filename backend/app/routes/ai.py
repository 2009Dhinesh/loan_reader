"""AI module routes: OCR status, damage, evidence, fraud, policy, repair, pipeline."""
from __future__ import annotations

from pathlib import Path

from flask import current_app, g, request

from ..extensions import db
from ..models import (
    Claim,
    DamageAssessment,
    EvidenceCheck,
    FraudAssessment,
    RepairEstimate,
)
from ..services.assistant_service import generate_reply
from ..services.damage_service import analyse_image
from ..services.evidence_service import run_evidence_check
from ..services.fraud_service import assess_claim
from ..services.notification_service import get_owned_claim, notify, set_claim_status
from ..services.ocr_service import tesseract_available
from ..services.policy_service import validate_claim_policy
from ..services.repair_service import estimate_repair
from ..utils.constants import DAMAGE_CATEGORIES, STATUS_ORDER
from ..utils.files import save_upload
from ..utils.responses import ApiError, created, ok
from ..utils.security import auth_required
from ..utils.validators import sanitize
from .helpers import commit, json_body


def _advance(claim: Claim, target: str, note: str) -> None:
    """Advance the claim only to a later stage, never backwards."""
    if STATUS_ORDER.get(claim.status, 0) < STATUS_ORDER.get(target, 0):
        set_claim_status(claim, target, note, actor="AI engine")


def _save_evidence(claim: Claim, result: dict) -> EvidenceCheck:
    record = EvidenceCheck(
        claim_id=claim.id,
        completeness=result["completeness"],
        status=result["status"],
        checklist=result["checklist"],
        missing=result["missing"],
        actions=result["actions"],
        mode=result["mode"],
    )
    db.session.add(record)
    return record


def _save_fraud(claim: Claim, result: dict) -> FraudAssessment:
    record = FraudAssessment(
        claim_id=claim.id,
        risk_score=result["risk_score"],
        risk_level=result["risk_level"],
        indicators=result["indicators"],
        model_name=result["model_name"],
        mode=result["mode"],
    )
    db.session.add(record)
    claim.risk_level = result["risk_level"]
    claim.risk_score = result["risk_score"]
    return record


def _save_repair(claim: Claim, result: dict) -> RepairEstimate:
    record = RepairEstimate(
        claim_id=claim.id,
        currency=result["currency"],
        line_items=result["line_items"],
        subtotal=result["subtotal"],
        labor_cost=result["labor_cost"],
        tax_amount=result["tax_amount"],
        total_amount=result["total_amount"],
        disclaimer=result["disclaimer"],
        mode=result["mode"],
    )
    db.session.add(record)
    claim.estimated_repair_cost = result["total_amount"]
    return record


def register_routes(bp):
    @bp.get("/ai/status")
    @auth_required
    def ai_status():
        tesseract_ok, tesseract_reason = tesseract_available()
        try:
            import cv2  # noqa: F401

            opencv_ok = True
        except Exception:
            opencv_ok = False
        try:
            import sklearn  # noqa: F401

            sklearn_ok = True
        except Exception:
            sklearn_ok = False
        try:
            import tensorflow  # noqa: F401

            tensorflow_ok = True
        except Exception:
            tensorflow_ok = False
        damage_model = Path(current_app.config["DAMAGE_MODEL_PATH"]).exists()
        fraud_model = Path(current_app.config["FRAUD_MODEL_PATH"]).exists()
        return ok(
            {
                "ocr": {
                    "engine": "Tesseract OCR",
                    "available": tesseract_ok,
                    "detail": tesseract_reason,
                    "demo_fallback": True,
                },
                "image_processing": {"engine": "OpenCV", "available": opencv_ok},
                "damage_detection": {
                    "engine": "TensorFlow/Keras",
                    "tensorflow_available": tensorflow_ok,
                    "trained_model_present": damage_model,
                    "mode": "trained_model" if (tensorflow_ok and damage_model) else "heuristic_demo",
                    "detail": (
                        "Trained Keras model loaded."
                        if tensorflow_ok and damage_model
                        else "No trained model available. OpenCV heuristic demo mode is used and clearly labelled."
                    ),
                },
                "fraud_detection": {
                    "engine": "scikit-learn IsolationForest + rules",
                    "sklearn_available": sklearn_ok,
                    "persisted_model_present": fraud_model,
                    "mode": "hybrid" if sklearn_ok else "rules_only",
                    "detail": (
                        "IsolationForest baseline trained on a synthetic normal-claim distribution; "
                        "combined with explainable rules. Flag-for-review only."
                    ),
                },
                "assistant": {"engine": "Rule-based assistant", "external_llm": False},
                "demo_mode": current_app.config.get("AI_DEMO_MODE", "auto"),
            }
        )

    @bp.get("/ai/labels")
    @auth_required
    def labels():
        return ok(
            {
                "damage_categories": DAMAGE_CATEGORIES,
                "severity_levels": ["none", "minor", "moderate", "severe"],
            }
        )

    # ------------------------------------------------------------- damage
    @bp.post("/claims/<int:claim_id>/damage-analysis")
    @auth_required
    def damage_analysis(claim_id):
        claim = get_owned_claim(g.current_user, claim_id)
        images = request.files.getlist("images")
        single = request.files.get("image")
        if single and single.filename:
            images.append(single)
        images = [image for image in images if image and image.filename]
        if not images:
            raise ApiError("Upload at least one vehicle photograph.", 400, "image_missing")
        if len(images) > 6:
            raise ApiError("Analyse at most 6 images at a time.", 400, "too_many_files")

        results = []
        for image in images:
            saved = save_upload(
                image,
                f"users/{claim.user_id}/claims/{claim.id}/damage_images",
                current_app.config["ALLOWED_IMAGE_EXTENSIONS"],
            )
            try:
                analysis = analyse_image(saved["absolute_path"])
            except Exception as exc:
                raise ApiError(f"Image analysis failed: {exc}", 422, "analysis_failed") from exc
            record = DamageAssessment(
                claim_id=claim.id,
                image_path=saved["relative_path"],
                category=analysis["category"],
                confidence=analysis["confidence"],
                severity=analysis["severity"],
                location=analysis.get("location"),
                scores=analysis.get("scores", {}),
                engine=analysis["engine"],
                mode=analysis["mode"],
                notes=analysis["notes"],
            )
            db.session.add(record)
            db.session.flush()
            payload = record.to_dict()
            payload["model_available"] = analysis.get("model_available", False)
            if analysis.get("signals"):
                payload["signals"] = analysis["signals"]
            results.append(payload)

        if results:
            primary = max(results, key=lambda item: item["confidence"])
            _advance(
                claim,
                "ai_assessment",
                f"AI analysed {len(results)} photograph(s). Primary finding: "
                f"{primary['category'].replace('_', ' ')} ({primary['confidence']:.0%} confidence, {primary['mode']}).",
            )
            notify(
                claim.user_id,
                "AI damage assessment ready",
                f"{claim.claim_reference}: {len(results)} image(s) analysed. Review the AI findings and limitations.",
                "info",
                claim.id,
            )
        commit()
        return created(
            {
                "assessments": results,
                "primary": max(results, key=lambda item: item["confidence"]) if results else None,
                "disclaimer": (
                    "AI damage detection is decision support. Heuristic-demo results are not a validated "
                    "damage assessment and must be confirmed by a surveyor."
                ),
            },
            "Damage analysis completed.",
        )

    # ----------------------------------------------------------- evidence
    @bp.post("/claims/<int:claim_id>/evidence-check")
    @auth_required
    def evidence_check(claim_id):
        claim = get_owned_claim(g.current_user, claim_id)
        result = run_evidence_check(claim)
        record = _save_evidence(claim, result)
        _advance(
            claim,
            "evidence_verification",
            f"Evidence completeness {result['completeness']:.0f}%. "
            f"{len(result['missing'])} required item(s) missing.",
        )
        if result["missing"]:
            notify(
                claim.user_id,
                "Missing documents detected",
                f"{claim.claim_reference}: " + ", ".join(result["missing"][:4]),
                "warning",
                claim.id,
            )
        commit()
        return ok({"evidence": record.to_dict()}, "Evidence check completed.")

    # -------------------------------------------------------------- fraud
    @bp.post("/claims/<int:claim_id>/fraud-check")
    @auth_required
    def fraud_check(claim_id):
        claim = get_owned_claim(g.current_user, claim_id)
        result = assess_claim(claim)
        record = _save_fraud(claim, result)
        if result["risk_level"] in {"medium", "high"}:
            notify(
                claim.user_id,
                "Claim flagged for manual review",
                f"{claim.claim_reference}: risk level {result['risk_level']}. "
                "This is a review flag, not a fraud finding.",
                "warning",
                claim.id,
            )
        commit()
        payload = record.to_dict()
        payload["features"] = result["features"]
        payload["disclaimer"] = result["disclaimer"]
        return ok({"fraud": payload}, "Fraud risk assessment completed.")

    # ------------------------------------------------------------- policy
    @bp.post("/claims/<int:claim_id>/policy-validation")
    @auth_required
    def policy_validation(claim_id):
        claim = get_owned_claim(g.current_user, claim_id)
        result = validate_claim_policy(claim)
        claim.policy_validation = result
        if result["status"] != "valid":
            notify(
                claim.user_id,
                "Policy verification needs attention",
                f"{claim.claim_reference}: {result['summary']}",
                "warning",
                claim.id,
            )
        commit()
        return ok({"policy": result}, "Policy validation completed.")

    # ------------------------------------------------------------- repair
    @bp.post("/claims/<int:claim_id>/repair-estimate")
    @auth_required
    def repair_estimate(claim_id):
        claim = get_owned_claim(g.current_user, claim_id)
        result = estimate_repair(claim)
        record = _save_repair(claim, result)
        _advance(
            claim,
            "evidence_verification",
            f"Indicative repair estimate generated: {result['total_amount']:,.0f} {result['currency']}.",
        )
        commit()
        payload = record.to_dict()
        payload["cost_table_note"] = result.get("cost_table_note")
        payload["damage_categories"] = result.get("damage_categories", [])
        return ok({"repair": payload}, "Preliminary repair estimate generated.")

    # ------------------------------------------------------------- pipeline
    @bp.post("/claims/<int:claim_id>/pipeline")
    @auth_required
    def run_pipeline(claim_id):
        claim = get_owned_claim(g.current_user, claim_id)
        if not claim.documents:
            raise ApiError(
                "Upload at least one document before running the AI pipeline.",
                422,
                "documents_required",
            )

        policy_result = validate_claim_policy(claim)
        claim.policy_validation = policy_result

        evidence_result = run_evidence_check(claim)
        evidence_record = _save_evidence(claim, evidence_result)

        fraud_result = assess_claim(claim)
        fraud_record = _save_fraud(claim, fraud_result)

        repair_payload = None
        if claim.damage_assessments:
            try:
                repair_result = estimate_repair(claim)
                repair_payload = _save_repair(claim, repair_result).to_dict()
                repair_payload["cost_table_note"] = repair_result.get("cost_table_note")
            except ApiError as exc:
                # Do not roll back the whole transaction: the estimate service
                # only raises before writing anything. The prior evidence/fraud
                # results must be preserved.
                repair_payload = None
                current_app.logger.warning("Repair estimate skipped: %s", exc.message)

        summary = (
            f"AI pipeline completed. Evidence {evidence_result['completeness']:.0f}%, "
            f"risk {fraud_result['risk_level']}, policy {policy_result['status']}."
        )
        set_claim_status(claim, "under_review", summary, actor="AI pipeline")
        notify(
            claim.user_id,
            "Claim under review",
            f"{claim.claim_reference} passed AI checks and is now with a claims officer.",
            "info",
            claim.id,
        )
        commit()
        return ok(
            {
                "policy": policy_result,
                "evidence": evidence_record.to_dict(),
                "fraud": {**fraud_record.to_dict(), "features": fraud_result["features"]},
                "repair": repair_payload,
                "claim": claim.to_dict(include_details=True),
                "disclaimer": (
                    "AI outputs support human review. They are not an insurance decision, and a risk "
                    "flag is not proof of fraud."
                ),
            },
            "AI pipeline completed. Claim moved to manual review.",
        )

    # ------------------------------------------------------------ assistant
    @bp.post("/assistant/chat")
    @auth_required
    def assistant_chat():
        payload = json_body()
        message = sanitize(payload.get("message"), 2000)
        if not message:
            raise ApiError("Please type a question.", 422, "validation_error")
        claim = None
        claim_id = payload.get("claim_id")
        if claim_id:
            try:
                claim = get_owned_claim(g.current_user, int(claim_id))
            except (ValueError, ApiError):
                claim = None
        result = generate_reply(message, claim)
        result["reply_to"] = message
        return ok(result)
