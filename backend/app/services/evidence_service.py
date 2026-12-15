"""AI Evidence Gap Detector - transparent rule-based completeness engine.

It scores six evidence groups, returns a checklist, and produces concrete next
actions. It is deliberately rule-based so every result can be explained in a
final-year project viva.
"""
from __future__ import annotations

from ..utils.constants import DOCUMENT_TYPES, REQUIRED_DOCUMENT_TYPES


def _item(key, label, state, detail, category, weight):
    return {
        "key": key,
        "label": label,
        "state": state,  # complete | pending | warning
        "detail": detail,
        "category": category,
        "weight": weight,
    }


def run_evidence_check(claim) -> dict:
    docs_by_type: dict[str, list] = {}
    for doc in claim.documents:
        docs_by_type.setdefault(doc.doc_type, []).append(doc)

    checklist = []
    missing = []
    actions = []

    # 1. Mandatory documents ------------------------------------------------
    for doc_type in REQUIRED_DOCUMENT_TYPES:
        label = DOCUMENT_TYPES[doc_type]
        docs = docs_by_type.get(doc_type, [])
        if not docs:
            checklist.append(
                _item(f"doc_{doc_type}", label, "pending", f"{label} has not been uploaded.", "documents", 14)
            )
            missing.append(label)
            actions.append(f"Upload your {label.lower()}.")
            continue

        unreadable = [
            d
            for d in docs
            if d.doc_type != "damage_photo"
            and (d.verification_status == "failed" or (d.readability_score is not None and d.readability_score < 0.4))
        ]
        if unreadable:
            checklist.append(
                _item(
                    f"doc_{doc_type}",
                    label,
                    "warning",
                    f"{label} was uploaded but could not be read clearly. Re-upload a sharper image.",
                    "documents",
                    14,
                )
            )
            actions.append(f"Re-upload a clearer photo or PDF of your {label.lower()}.")
        else:
            checklist.append(
                _item(f"doc_{doc_type}", label, "complete", f"{label} uploaded and readable.", "documents", 14)
            )

    # 2. Damage photographs -------------------------------------------------
    photos = docs_by_type.get("damage_photo", []) + [
        d for d in claim.documents if d.mime_type and d.mime_type.startswith("image/")
    ]
    unique_photos = {p.id: p for p in photos if p}
    if len(unique_photos) >= 2:
        checklist.append(
            _item("damage_photos", "Damage photographs", "complete",
                  f"{len(unique_photos)} vehicle photographs uploaded.", "photos", 10)
        )
    elif len(unique_photos) == 1:
        checklist.append(
            _item("damage_photos", "Damage photographs", "warning",
                  "Only one photograph uploaded. Multiple angles improve assessment.", "photos", 10)
        )
        actions.append("Add at least one more photograph from a different angle.")
    else:
        checklist.append(
            _item("damage_photos", "Damage photographs", "pending",
                  "No damage photographs uploaded.", "photos", 10)
        )
        missing.append("Vehicle damage photographs")
        actions.append("Capture clear photographs of the damaged vehicle.")

    # 3. Accident information ----------------------------------------------
    info_missing = []
    if not claim.accident_location:
        info_missing.append("accident location")
    if not claim.accident_description or len(claim.accident_description.strip()) < 20:
        info_missing.append("a detailed accident description")
    if not claim.accident_date:
        info_missing.append("accident date")
    if not claim.accident_type:
        info_missing.append("accident type")
    if not (claim.contact_phone or claim.contact_email):
        info_missing.append("contact information")

    if info_missing:
        checklist.append(
            _item("accident_info", "Accident information", "warning",
                  "Missing or incomplete: " + ", ".join(info_missing) + ".", "information", 12)
        )
        actions.append("Complete the missing accident information: " + ", ".join(info_missing) + ".")
    else:
        checklist.append(
            _item("accident_info", "Accident information", "complete",
                  "Accident date, time, location, type and description are recorded.", "information", 12)
        )

    # 4. OCR verification of documents --------------------------------------
    text_docs = [d for d in claim.documents if d.doc_type != "damage_photo"]
    verified = [d for d in text_docs if d.verification_status == "verified"]
    if not text_docs:
        checklist.append(
            _item("ocr_verification", "Document text verification", "pending",
                  "No text documents available for verification.", "verification", 12)
        )
    elif len(verified) == len(text_docs):
        demo = any(d.mode == "demo" for d in verified)
        checklist.append(
            _item("ocr_verification", "Document text verification", "complete",
                  f"All {len(verified)} documents processed" + (" (demo OCR mode)." if demo else "."),
                  "verification", 12)
        )
    else:
        checklist.append(
            _item("ocr_verification", "Document text verification", "warning",
                  f"{len(verified)} of {len(text_docs)} documents verified.", "verification", 12)
        )
        actions.append("Re-scan documents that failed text verification.")

    # 5. Policy validation ---------------------------------------------------
    validation = claim.policy_validation or {}
    policy_status = validation.get("status")
    if policy_status == "valid":
        checklist.append(
            _item("policy_validation", "Policy coverage validation", "complete",
                  validation.get("summary", "Policy validation passed."), "policy", 14)
        )
    elif policy_status in {"invalid", "unverified"}:
        checklist.append(
            _item("policy_validation", "Policy coverage validation", "warning",
                  validation.get("summary", "Policy requires manual review."), "policy", 14)
        )
        actions.append("Review your policy details or contact support to confirm coverage.")
    else:
        checklist.append(
            _item("policy_validation", "Policy coverage validation", "pending",
                  "Policy validation has not been run.", "policy", 14)
        )
        actions.append("Run policy coverage validation for this claim.")

    # 6. AI damage assessment ------------------------------------------------
    if claim.damage_assessments:
        checklist.append(
            _item("damage_assessment", "AI damage assessment", "complete",
                  f"{len(claim.damage_assessments)} image(s) analysed.", "assessment", 8)
        )
    else:
        checklist.append(
            _item("damage_assessment", "AI damage assessment", "pending",
                  "No damage photographs have been analysed.", "assessment", 8)
        )
        actions.append("Run AI damage detection on your vehicle photographs.")

    # 7. Supporting evidence (bonus, not mandatory) --------------------------
    supporting = len(docs_by_type.get("supporting_evidence", [])) + len(docs_by_type.get("fir", []))
    if supporting:
        checklist.append(
            _item("supporting_evidence", "Supporting evidence", "complete",
                  f"{supporting} supporting document(s) attached.", "supporting", 6)
        )
    else:
        checklist.append(
            _item("supporting_evidence", "Supporting evidence", "warning",
                  "No optional supporting evidence (FIR, witness statement, repair invoice).", "supporting", 6)
        )
        actions.append("Attach optional supporting evidence such as an FIR or repair invoice if available.")

    total_weight = sum(item["weight"] for item in checklist)
    earned = sum(
        item["weight"] * (1 if item["state"] == "complete" else 0.45 if item["state"] == "warning" else 0)
        for item in checklist
    )
    completeness = round((earned / total_weight) * 100, 1) if total_weight else 0.0

    if completeness >= 95:
        status = "complete"
    elif completeness >= 55:
        status = "partial"
    else:
        status = "incomplete"

    if completeness >= 95:
        actions.insert(0, "Evidence is complete. The claim can proceed to manual review.")
    elif not actions:
        actions.append("Review the checklist and complete the pending items.")

    return {
        "completeness": completeness,
        "status": status,
        "checklist": checklist,
        "missing": missing,
        "actions": list(dict.fromkeys(actions)),
        "mode": "rule_based",
    }
