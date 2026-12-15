"""Tesseract OCR service with preprocessing, field extraction and demo fallback.

Real OCR is used whenever Tesseract is available. When it is not installed the
service returns a clearly labelled demo extraction (mode="demo") so the full app
flow can be demonstrated; the UI shows a "DEMO MODE" banner and the README
explains how to enable real OCR.
"""
from __future__ import annotations

import io
import os
import re
import shutil
from datetime import datetime, timedelta
from pathlib import Path

from flask import current_app

from ..utils.time_utils import normalize_registration, parse_date

FIELD_PATTERNS = {
    "registration_number": [
        r"\b([A-Z]{2}[\s\-]?\d{1,2}[\s\-]?[A-Z]{1,2}[\s\-]?\d{4})\b",
        r"registration\s*(?:no|number)?[:\s]*([A-Z0-9\- ]{6,18})",
    ],
    "policy_number": [
        r"policy\s*(?:no|number|#)?[:\s]*([A-Z0-9\-\/]{5,30})",
        r"policy\s*id[:\s]*([A-Z0-9\-\/]{5,30})",
    ],
    "licence_number": [
        r"(?:licen[cs]e|dl)\s*(?:no|number)?[:\s]*([A-Z0-9\-\/]{6,25})",
    ],
    "name": [
        r"(?:name\s*of\s*(?:the\s*)?(?:insured|owner|holder)|insured\s*name|name)[:\s]*([A-Z][A-Za-z .]{3,60})",
    ],
    "insurer": [
        r"(?:insurer|insurance\s*company|company)[:\s]*([A-Z][A-Za-z0-9 .,&()-]{3,60})",
    ],
    "vehicle_model": [
        r"(?:vehicle\s*model|model)[:\s]*([A-Za-z0-9 .\-]{2,50})",
    ],
    "chassis_number": [
        r"(?:chassis|vin)\s*(?:no|number)?[:\s]*([A-Z0-9]{8,20})",
    ],
    "engine_number": [
        r"engine\s*(?:no|number)?[:\s]*([A-Z0-9]{6,20})",
    ],
    "coverage_amount": [
        r"(?:sum\s*insured|coverage|idv)[:\s]*(?:rs\.?|inr|₹)?\s*([0-9,]{4,15})",
    ],
}

DATE_RE = re.compile(r"\b(\d{1,2}[\/\-.]\d{1,2}[\/\-.]\d{2,4})\b")
DATE_LABELS = {
    "valid_from": [r"valid\s*from", r"start\s*date", r"issue\s*date", r"from"],
    "valid_to": [r"valid\s*(?:to|upto|until)", r"expiry", r"expires", r"end\s*date", r"to"],
    "date_of_birth": [r"date\s*of\s*birth", r"dob", r"birth"],
}


def tesseract_available() -> tuple[bool, str]:
    cmd = current_app.config.get("TESSERACT_CMD") or os.getenv("TESSERACT_CMD", "")
    if cmd and Path(cmd).exists():
        os.environ["TESSERACT_CMD"] = cmd
    elif not cmd:
        for candidate in [
            r"C:\Program Files\Tesseract-OCR\tesseract.exe",
            r"C:\Program Files (x86)\Tesseract-OCR\tesseract.exe",
        ]:
            if Path(candidate).exists():
                os.environ["TESSERACT_CMD"] = candidate
                break
    if not (cmd or os.environ.get("TESSERACT_CMD") or shutil.which("tesseract")):
        return False, "Tesseract binary not found on PATH."
    try:
        import pytesseract

        pytesseract.get_tesseract_version()
        return True, "tesseract"
    except Exception as exc:  # pragma: no cover - environment dependent
        return False, f"Tesseract unavailable: {exc}"


def _demo_allowed() -> bool:
    mode = (current_app.config.get("AI_DEMO_MODE") or "auto").lower()
    if mode == "false":
        return False
    return True


def preprocess_image(path: str):
    """Return a cleaned image ready for OCR, or None if OpenCV is unavailable."""
    try:
        import cv2
        import numpy as np

        image = cv2.imread(path)
        if image is None:
            return None
        height, width = image.shape[:2]
        if max(height, width) < 1400:
            scale = 1400 / max(height, width)
            image = cv2.resize(image, None, fx=scale, fy=scale, interpolation=cv2.INTER_CUBIC)
        gray = cv2.cvtColor(image, cv2.COLOR_BGR2GRAY)
        gray = cv2.bilateralFilter(gray, 9, 75, 75)
        gray = cv2.adaptiveThreshold(
            gray, 255, cv2.ADAPTIVE_THRESH_GAUSSIAN_C, cv2.THRESH_BINARY, 31, 15
        )
        return gray, np
    except Exception:
        return None


def _read_pdf_text(path: str) -> str:
    try:
        from pypdf import PdfReader

        reader = PdfReader(path)
        return "\n".join((page.extract_text() or "") for page in reader.pages[:6])
    except Exception:
        return ""


def _run_tesseract(path: str, extension: str) -> tuple[str, float, str]:
    import pytesseract
    from PIL import Image

    notes = []
    prepared = preprocess_image(path) if extension != "pdf" else None
    if extension == "pdf":
        text = _read_pdf_text(path)
        if len(text.strip()) < 35:
            notes.append("The PDF contains little machine-readable text (possibly a scan).")
        return text, min(1.0, len(text.strip()) / 600), "; ".join(notes)

    if prepared is not None:
        image = prepared[0]
        notes.append("OpenCV adaptive-threshold preprocessing applied.")
    else:
        image = Image.open(path).convert("L")
        notes.append("OpenCV unavailable; Pillow grayscale preprocessing used.")

    data = pytesseract.image_to_data(
        image, output_type=pytesseract.Output.DICT, config="--oem 3 --psm 6"
    )
    confidences = [int(c) for c in data.get("conf", []) if str(c).lstrip("-").isdigit() and int(c) >= 0]
    text = pytesseract.image_to_string(image, config="--oem 3 --psm 6")
    mean_conf = (sum(confidences) / len(confidences) / 100) if confidences else 0.0
    alnum = sum(ch.isalnum() for ch in text)
    density = min(1.0, alnum / 350)
    readability = round(min(0.98, mean_conf * 0.75 + density * 0.25), 3)
    return text, readability, "; ".join(notes)


def extract_fields(text: str) -> dict:
    cleaned = re.sub(r"[ \t]+", " ", text)
    fields = {}
    for key, patterns in FIELD_PATTERNS.items():
        for pattern in patterns:
            match = re.search(pattern, cleaned, re.IGNORECASE)
            if match:
                value = match.group(1).strip(" .:,;")
                if value:
                    fields[key] = value
                    break

    if "registration_number" in fields:
        fields["registration_number"] = normalize_registration(fields["registration_number"])

    for label, patterns in DATE_LABELS.items():
        for pattern in patterns:
            line_match = re.search(pattern + r"[^\n]{0,30}", cleaned, re.IGNORECASE)
            if not line_match:
                continue
            dates = DATE_RE.findall(line_match.group(0))
            if dates:
                parsed = parse_date(dates[0].replace(".", "-"))
                if parsed:
                    fields[label] = parsed.isoformat()
                break

    if "coverage_amount" in fields:
        try:
            fields["coverage_amount"] = float(fields["coverage_amount"].replace(",", ""))
        except ValueError:
            fields.pop("coverage_amount")
    return fields


def _verify_fields(doc_type: str, fields: dict, readability: float, has_text: bool) -> tuple[str, list[str]]:
    notes = []
    required = {
        "rc": ["registration_number"],
        "driving_licence": ["licence_number"],
        "insurance_policy": ["policy_number"],
        "supporting_evidence": [],
        "fir": [],
    }.get(doc_type, [])

    if doc_type == "damage_photo":
        return "verified", ["Photograph stored for AI damage analysis. OCR is not required."]

    if not has_text:
        return "failed", ["No readable text was extracted."]

    missing = [field.replace("_", " ") for field in required if not fields.get(field)]
    if missing:
        notes.append("Missing expected field(s): " + ", ".join(missing) + ".")
    if readability and readability < 0.35:
        notes.append(f"Low OCR readability ({readability:.0%}). A sharper scan is recommended.")
    if missing or (readability and readability < 0.35):
        return "needs_review", notes
    notes.append("Required document fields were detected.")
    return "verified", notes


def _demo_extraction(claim, doc_type: str, reason: str) -> dict:
    name = claim.owner.full_name if claim and claim.owner else "Demo Policyholder"
    today = datetime.utcnow().date()
    fields = {
        "registration_number": normalize_registration(claim.vehicle_registration) if claim else "MH12AB1234",
        "name": name,
        "policy_number": claim.policy_number if claim else "POL-DEMO-0001",
        "insurer_name": "ClaimShield Demo Insurance",
        "vehicle_model": claim.vehicle_model if claim else "Demo Vehicle",
        "chassis_number": "DEMOCHASSIS000123",
        "engine_number": "DEMOENGINE00123",
        "valid_from": (today - timedelta(days=200)).isoformat(),
        "valid_to": (today + timedelta(days=165)).isoformat(),
        "coverage_amount": 750000.0,
    }
    if doc_type == "driving_licence":
        fields["licence_number"] = "DL-DEMO-2026-0042"
        fields["date_of_birth"] = "1995-06-15"
    if doc_type == "rc":
        fields.pop("policy_number", None)
    if doc_type == "insurance_policy":
        fields.pop("licence_number", None)
    text = "\n".join(f"{key.replace('_', ' ').title()}: {value}" for key, value in fields.items())
    return {
        "text": text,
        "fields": fields,
        "readability": 0.82,
        "verification_status": "verified",
        "engine": "demo_ocr",
        "mode": "demo",
        "notes": f"{reason} A clearly-labelled demo extraction was generated. Install Tesseract OCR for real extraction.",
    }


def process_document(claim, doc_type: str, path: str, extension: str) -> dict:
    available, reason = tesseract_available()
    demo_config = (current_app.config.get("AI_DEMO_MODE") or "auto").lower() == "true"

    if doc_type == "damage_photo":
        return {
            "text": "",
            "fields": {},
            "readability": 1.0,
            "verification_status": "verified",
            "engine": "none_required",
            "mode": "n/a",
            "notes": "Photograph stored for AI damage analysis.",
        }

    if available and not demo_config:
        try:
            text, readability, preprocessing_notes = _run_tesseract(path, extension)
            fields = extract_fields(text)
            status, notes = _verify_fields(doc_type, fields, readability, len(text.strip()) >= 20)
            if preprocessing_notes:
                notes.append(preprocessing_notes)
            return {
                "text": text.strip(),
                "fields": fields,
                "readability": readability,
                "verification_status": status,
                "engine": "tesseract_5",
                "mode": "real",
                "notes": " ".join(notes),
            }
        except Exception as exc:
            reason = f"OCR failed: {exc}"

    if _demo_allowed():
        return _demo_extraction(claim, doc_type, reason)

    return {
        "text": "",
        "fields": {},
        "readability": 0.0,
        "verification_status": "failed",
        "engine": "tesseract",
        "mode": "unavailable",
        "notes": f"OCR unavailable: {reason}",
    }
