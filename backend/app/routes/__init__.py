"""REST API blueprint composed of all route modules."""
from flask import Blueprint

api_bp = Blueprint("api", __name__)

from . import ai, auth, claims, dashboard, documents, notifications, system, vehicles  # noqa: E402

auth.register_routes(api_bp)
vehicles.register_routes(api_bp)
claims.register_routes(api_bp)
documents.register_routes(api_bp)
ai.register_routes(api_bp)
notifications.register_routes(api_bp)
dashboard.register_routes(api_bp)
system.register_routes(api_bp)

__all__ = ["api_bp"]
