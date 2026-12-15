"""Shared constants for the ClaimShield AI domain."""
from __future__ import annotations

CLAIM_STATUSES = [
    "submitted",
    "documents_verification",
    "ai_assessment",
    "evidence_verification",
    "under_review",
    "approved",
    "rejected",
]

STATUS_LABELS = {
    "submitted": "Claim Submitted",
    "documents_verification": "Document Verification",
    "ai_assessment": "AI Damage Assessment",
    "evidence_verification": "Evidence Verification",
    "under_review": "Claim Under Review",
    "approved": "Approved",
    "rejected": "Rejected",
}

TIMELINE_STAGES = [
    {"key": "submitted", "label": "Claim Submitted", "icon": "upload_file"},
    {"key": "documents_verification", "label": "Document Verification", "icon": "document_scanner"},
    {"key": "ai_assessment", "label": "AI Damage Assessment", "icon": "car_crash"},
    {"key": "evidence_verification", "label": "Evidence Verification", "icon": "fact_check"},
    {"key": "under_review", "label": "Claim Under Review", "icon": "manage_search"},
    {"key": "decision", "label": "Final Decision", "icon": "verified"},
]

STATUS_ORDER = {status: index for index, status in enumerate(CLAIM_STATUSES)}

DOCUMENT_TYPES = {
    "rc": "Vehicle Registration Certificate",
    "driving_licence": "Driving Licence",
    "insurance_policy": "Insurance Policy",
    "damage_photo": "Vehicle Damage Photograph",
    "supporting_evidence": "Supporting Evidence",
    "fir": "FIR / Police Report",
    "repair_invoice": "Repair Invoice",
}

REQUIRED_DOCUMENT_TYPES = ["rc", "driving_licence", "insurance_policy", "damage_photo"]

DAMAGE_CATEGORIES = [
    "scratch",
    "dent",
    "broken_glass",
    "bumper_damage",
    "other_damage",
]

RISK_LEVELS = ["low", "medium", "high"]

ACCIDENT_TYPES = [
    "collision",
    "scrape",
    "flood",
    "fire",
    "theft",
    "vandalism",
    "hail",
    "other",
]
