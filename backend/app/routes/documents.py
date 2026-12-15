"""Document upload, OCR processing and secure file serving."""
from __future__ import annotations

from pathlib import Path

from flask import g, request, send_file

from ..extensions import db
from ..models import Claim, ClaimDocument, DamageAssessment
from ..services.notification_service import get_owned_claim, notify, set_claim_status
from ..services.ocr_service import process_document
from ..utils.constants import DOCUMENT_TYPES
from ..utils.files import delete_upload, resolve_upload, save_upload
from ..utils.responses import ApiError, created, ok
from ..utils.security import auth_required
from .helpers import commit, json_body


def _owned_document(user, document_id: int) -> ClaimDocument:
    document = db.session.get(ClaimDocument, document_id)
    if not document:
        raise ApiError("Document not found.", 404, "document_not_found")
    claim = db.session.get(Claim, document.claim_id)
    if not claim or claim.user_id != user.id:
        raise ApiError("You do not have access to this document.", 403, "forbidden")
    return document


def register_routes(bp):
    @bp.get("/claims/<int:claim_id>/documents")
    @auth_required
    def list_documents(claim_id):
        claim = get_owned_claim(g.current_user, claim_id)
        return ok(
            {
                "documents": [doc.to_dict() for doc in claim.documents],
                "types": DOCUMENT_TYPES,
            }
        )

    @bp.post("/claims/<int:claim_id>/documents")
    @auth_required
    def upload_documents(claim_id):
        claim = get_owned_claim(g.current_user, claim_id)
        if claim.status in {"approved", "rejected"}:
            raise ApiError("Decided claims cannot accept new documents.", 409, "claim_locked")

        doc_type = (request.form.get("doc_type") or "").strip().lower()
        if doc_type not in DOCUMENT_TYPES:
            raise ApiError(
                "Invalid document type. Choose one of: " + ", ".join(DOCUMENT_TYPES.keys()),
                422,
                "invalid_doc_type",
            )

        files = request.files.getlist("files")
        single = request.files.get("file")
        if single and single.filename:
            files.append(single)
        files = [file for file in files if file and file.filename]
        if not files:
            raise ApiError("Please attach at least one file.", 400, "file_missing")
        max_files = 8
        if len(files) > max_files:
            raise ApiError(f"Upload at most {max_files} files at a time.", 400, "too_many_files")

        run_ocr = (request.form.get("run_ocr", "true").lower() != "false") and doc_type != "damage_photo"
        uploaded = []
        for file in files:
            saved = save_upload(file, f"users/{claim.user_id}/claims/{claim.id}/{doc_type}")
            document = ClaimDocument(
                claim_id=claim.id,
                doc_type=doc_type,
                file_name=saved["file_name"],
                file_path=saved["relative_path"],
                mime_type=saved["mime_type"],
                file_size=saved["size"],
                verification_status="pending" if run_ocr else "stored",
            )
            db.session.add(document)
            db.session.flush()

            if run_ocr:
                result = process_document(claim, doc_type, saved["absolute_path"], saved["extension"])
                document.ocr_text = result["text"]
                document.ocr_fields = result["fields"]
                document.readability_score = result["readability"]
                document.verification_status = result["verification_status"]
                document.engine = result["engine"]
                document.mode = result["mode"]
                document.notes = result["notes"]
            elif doc_type == "damage_photo":
                document.verification_status = "verified"
                document.engine = "none_required"
                document.mode = "n/a"
                document.notes = "Photograph stored for AI damage analysis."
            uploaded.append(document)

        if claim.status == "submitted":
            set_claim_status(
                claim,
                "documents_verification",
                f"{len(uploaded)} document(s) uploaded. Document verification started.",
                actor="system",
            )
        else:
            notify(
                claim.user_id,
                "Document uploaded",
                f"{len(uploaded)} new document(s) added to {claim.claim_reference}.",
                "info",
                claim.id,
            )
        if any(doc.mode == "demo" for doc in uploaded):
            notify(
                claim.user_id,
                "Documents processed in demo mode",
                "Tesseract OCR is unavailable. Extracted fields are demo data; install Tesseract for real OCR.",
                "warning",
                claim.id,
            )
        commit()
        return created(
            {"documents": [doc.to_dict() for doc in uploaded]}, "Documents uploaded successfully."
        )

    @bp.post("/documents/<int:document_id>/ocr")
    @auth_required
    def run_ocr(document_id):
        document = _owned_document(g.current_user, document_id)
        claim = db.session.get(Claim, document.claim_id)
        if document.doc_type == "damage_photo":
            raise ApiError(
                "Damage photographs are analysed by the damage detector, not OCR.",
                400,
                "ocr_not_applicable",
            )
        path = resolve_upload(document.file_path)
        result = process_document(claim, document.doc_type, str(path), path.suffix.lstrip(".").lower())
        document.ocr_text = result["text"]
        document.ocr_fields = result["fields"]
        document.readability_score = result["readability"]
        document.verification_status = result["verification_status"]
        document.engine = result["engine"]
        document.mode = result["mode"]
        document.notes = result["notes"]
        notify(
            claim.user_id,
            "Document re-verified",
            f"{document.file_name}: {document.verification_status.replace('_', ' ')} ({document.mode} mode).",
            "info" if document.verification_status == "verified" else "warning",
            claim.id,
        )
        commit()
        return ok({"document": document.to_dict()}, "Document processed.")

    @bp.get("/documents/<int:document_id>/file")
    @auth_required
    def serve_document(document_id):
        document = _owned_document(g.current_user, document_id)
        path = resolve_upload(document.file_path)
        return send_file(path, mimetype=document.mime_type, as_attachment=False, download_name=document.file_name)

    @bp.delete("/documents/<int:document_id>")
    @auth_required
    def remove_document(document_id):
        document = _owned_document(g.current_user, document_id)
        claim = db.session.get(Claim, document.claim_id)
        if claim.status in {"under_review", "approved", "rejected"}:
            raise ApiError("Documents cannot be removed once the claim is under review.", 409, "claim_locked")
        delete_upload(document.file_path)
        db.session.delete(document)
        commit()
        return ok(message="Document removed.")

    @bp.post("/claims/<int:claim_id>/documents/ocr-all")
    @auth_required
    def run_all_ocr(claim_id):
        claim = get_owned_claim(g.current_user, claim_id)
        results = []
        for document in claim.documents:
            if document.doc_type == "damage_photo":
                continue
            path = resolve_upload(document.file_path)
            result = process_document(
                claim, document.doc_type, str(path), path.suffix.lstrip(".").lower()
            )
            document.ocr_text = result["text"]
            document.ocr_fields = result["fields"]
            document.readability_score = result["readability"]
            document.verification_status = result["verification_status"]
            document.engine = result["engine"]
            document.mode = result["mode"]
            document.notes = result["notes"]
            results.append(document.to_dict())
        if not results:
            raise ApiError("There are no text documents to process.", 404, "no_documents")
        commit()
        return ok({"documents": results}, "All documents processed.")

    @bp.get("/damage-assessments/<int:assessment_id>/image")
    @auth_required
    def serve_damage_image(assessment_id):
        assessment = db.session.get(DamageAssessment, assessment_id)
        if not assessment:
            raise ApiError("Assessment not found.", 404, "assessment_not_found")
        claim = db.session.get(Claim, assessment.claim_id)
        if not claim or claim.user_id != g.current_user.id:
            raise ApiError("You do not have access to this image.", 403, "forbidden")
        path = resolve_upload(assessment.image_path)
        mime = "image/png"
        if path.suffix.lower() in {".jpg", ".jpeg"}:
            mime = "image/jpeg"
        elif path.suffix.lower() == ".webp":
            mime = "image/webp"
        return send_file(path, mimetype=mime, as_attachment=False)
