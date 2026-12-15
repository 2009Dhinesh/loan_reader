"""Dashboard aggregation routes."""
from __future__ import annotations

from flask import g

from ..services.claim_service import dashboard_stats
from ..utils.responses import ok
from ..utils.security import auth_required


def register_routes(bp):
    @bp.get("/dashboard/stats")
    @auth_required
    def stats():
        return ok({"stats": dashboard_stats(g.current_user)})

    @bp.get("/dashboard")
    @auth_required
    def dashboard():
        return ok(
            {
                "user": g.current_user.to_dict(),
                "stats": dashboard_stats(g.current_user),
            }
        )
