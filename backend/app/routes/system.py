"""Public system routes: health, configuration and AI transparency."""
from __future__ import annotations

from pathlib import Path

from flask import current_app
from sqlalchemy import text

from ..extensions import db
from ..utils.constants import ACCIDENT_TYPES, CLAIM_STATUSES, DOCUMENT_TYPES, STATUS_LABELS
from ..utils.responses import ok

APP_VERSION = "1.0.0"


def register_routes(bp):
    @bp.get("/health")
    def health():
        db_ok = True
        db_error = None
        try:
            db.session.execute(text("SELECT 1"))
        except Exception as exc:
            db_ok = False
            db_error = str(exc)
        engine = db.engine.url.get_backend_name() if db.engine else "unknown"
        return ok(
            {
                "status": "ok" if db_ok else "degraded",
                "service": "ClaimShield AI API",
                "version": APP_VERSION,
                "database": {
                    "engine": engine,
                    "connected": db_ok,
                    "fallback_active": current_app.config.get("DB_FALLBACK_ACTIVE", False),
                    "error": db_error,
                },
                "uploads_folder": str(Path(current_app.config["UPLOAD_FOLDER"])),
            }
        )

    @bp.get("/config")
    def app_config():
        return ok(
            {
                "app_name": "ClaimShield AI",
                "version": APP_VERSION,
                "currency": current_app.config.get("CURRENCY", "INR"),
                "claim_statuses": [
                    {"value": key, "label": STATUS_LABELS[key]} for key in CLAIM_STATUSES
                ],
                "document_types": DOCUMENT_TYPES,
                "accident_types": ACCIDENT_TYPES,
                "max_upload_mb": current_app.config["MAX_CONTENT_LENGTH"] // (1024 * 1024),
                "demo_mode": current_app.config.get("AI_DEMO_MODE", "auto"),
                "disclaimers": {
                    "damage": "AI damage detection is decision support and may use a labelled heuristic demo mode.",
                    "fraud": "Risk flags require human review and are not proof of fraud.",
                    "repair": "Repair estimates are indicative, not an insurance settlement.",
                    "assistant": "The in-app assistant is rule-based; no external LLM is used.",
                },
            }
        )
