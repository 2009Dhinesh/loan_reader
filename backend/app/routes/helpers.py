"""Shared route helpers."""
from __future__ import annotations

from flask import jsonify, request

from ..extensions import db
from ..utils.responses import ApiError


def json_body() -> dict:
    payload = request.get_json(silent=True)
    if payload is None:
        payload = request.form.to_dict()
    if not isinstance(payload, dict):
        raise ApiError("Request body must be a JSON object.", 400, "invalid_payload")
    return payload


def pagination_args(default_per_page: int = 20, max_per_page: int = 100):
    try:
        page = max(1, int(request.args.get("page", 1)))
        per_page = min(max_per_page, max(1, int(request.args.get("per_page", default_per_page))))
    except (TypeError, ValueError):
        raise ApiError("Invalid pagination parameters.", 400, "invalid_pagination")
    return page, per_page


def paginated(items, page, per_page, serializer=None):
    total = items.count() if hasattr(items, "count") else len(items)
    records = items.offset((page - 1) * per_page).limit(per_page).all() if hasattr(items, "offset") else items
    data = [serializer(item) if serializer else item for item in records]
    return {
        "items": data,
        "page": page,
        "per_page": per_page,
        "total": total,
        "pages": (total + per_page - 1) // per_page if per_page else 0,
    }


def commit():
    try:
        db.session.commit()
    except Exception:
        db.session.rollback()
        raise
