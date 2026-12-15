"""Preliminary repair cost estimation from configured workshop rates.

This is explicitly an indicative estimate - not an approved settlement.
"""
from __future__ import annotations

import json
from pathlib import Path

from flask import current_app

from ..models import DamageAssessment
from ..utils.responses import ApiError

DISCLAIMER = (
    "Indicative AI estimate only. It is based on detected damage categories and a demo "
    "workshop cost table. It is not an insurance offer, approval, or settlement. A licensed "
    "surveyor must inspect the vehicle and approve the final amount."
)


def load_cost_table() -> dict:
    path = Path(current_app.config["REPAIR_COST_TABLE_PATH"])
    if not path.exists():
        raise ApiError("Repair cost configuration is missing on the server.", 500, "config_missing")
    return json.loads(path.read_text(encoding="utf-8"))


def estimate_repair(claim) -> dict:
    table = load_cost_table()
    assessments = (
        DamageAssessment.query.filter_by(claim_id=claim.id)
        .order_by(DamageAssessment.created_at.desc())
        .all()
    )
    if not assessments:
        raise ApiError(
            "Run AI damage detection before requesting a repair estimate.",
            422,
            "damage_assessment_required",
        )

    # Keep the most confident assessment per damage category.
    best_by_category: dict[str, DamageAssessment] = {}
    for assessment in assessments:
        current = best_by_category.get(assessment.category)
        if current is None or (assessment.confidence or 0) > (current.confidence or 0):
            best_by_category[assessment.category] = assessment

    multiplier = float(
        table.get("vehicle_multipliers", {}).get((claim.vehicle_type or "car").lower(), 1.0)
    )
    line_items = []
    subtotal = 0.0

    for category, assessment in best_by_category.items():
        config = table["categories"].get(category)
        if not config:
            continue
        severity = (assessment.severity or "moderate").lower()
        if severity not in {"minor", "moderate", "severe"}:
            severity = "moderate"
        low, high = config[severity]
        midpoint = ((float(low) + float(high)) / 2) * multiplier
        if midpoint <= 0:
            continue
        subtotal += midpoint
        line_items.append(
            {
                "category": category,
                "label": config["label"],
                "part": config["part"],
                "severity": severity,
                "confidence": round(float(assessment.confidence or 0), 3),
                "range_low": round(float(low) * multiplier, 2),
                "range_high": round(float(high) * multiplier, 2),
                "amount": round(midpoint, 2),
                "source": assessment.engine or "damage_model",
            }
        )

    if not line_items:
        raise ApiError(
            "No repairable damage categories were found in the AI assessment.",
            422,
            "no_repairable_damage",
        )

    labour = subtotal * float(table.get("labour_rate", 0.18))
    tax = (subtotal + labour) * float(table.get("tax_rate", 0.18))
    total = subtotal + labour + tax

    return {
        "currency": table.get("currency", "INR"),
        "line_items": line_items,
        "subtotal": round(subtotal, 2),
        "labor_cost": round(labour, 2),
        "tax_amount": round(tax, 2),
        "total_amount": round(total, 2),
        "disclaimer": DISCLAIMER,
        "mode": "configured_cost_table",
        "cost_table_note": table.get("note"),
        "vehicle_multiplier": multiplier,
        "damage_categories": list(best_by_category.keys()),
    }
