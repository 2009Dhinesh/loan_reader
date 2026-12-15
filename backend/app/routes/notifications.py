"""Notification routes."""
from __future__ import annotations

from flask import g, request

from ..extensions import db
from ..models import Notification
from ..utils.responses import ApiError, ok
from ..utils.security import auth_required
from .helpers import commit, paginated, pagination_args


def register_routes(bp):
    @bp.get("/notifications")
    @auth_required
    def list_notifications():
        query = Notification.query.filter_by(user_id=g.current_user.id)
        if request.args.get("unread", "").lower() in {"1", "true", "yes"}:
            query = query.filter_by(is_read=False)
        query = query.order_by(Notification.created_at.desc())
        page, per_page = pagination_args(default_per_page=30, max_per_page=100)
        result = paginated(query, page, per_page, lambda item: item.to_dict())
        result["unread_count"] = Notification.query.filter_by(
            user_id=g.current_user.id, is_read=False
        ).count()
        return ok(result)

    @bp.get("/notifications/unread-count")
    @auth_required
    def unread_count():
        count = Notification.query.filter_by(user_id=g.current_user.id, is_read=False).count()
        return ok({"unread_count": count})

    @bp.patch("/notifications/<int:notification_id>/read")
    @auth_required
    def mark_read(notification_id):
        item = db.session.get(Notification, notification_id)
        if not item or item.user_id != g.current_user.id:
            raise ApiError("Notification not found.", 404, "notification_not_found")
        item.is_read = True
        commit()
        return ok({"notification": item.to_dict()}, "Notification marked as read.")

    @bp.patch("/notifications/read-all")
    @auth_required
    def mark_all_read():
        updated = Notification.query.filter_by(user_id=g.current_user.id, is_read=False).update(
            {"is_read": True}
        )
        commit()
        return ok({"updated": updated}, "All notifications marked as read.")

    @bp.delete("/notifications/<int:notification_id>")
    @auth_required
    def delete_notification(notification_id):
        item = db.session.get(Notification, notification_id)
        if not item or item.user_id != g.current_user.id:
            raise ApiError("Notification not found.", 404, "notification_not_found")
        db.session.delete(item)
        commit()
        return ok(message="Notification deleted.")

    @bp.delete("/notifications")
    @auth_required
    def clear_notifications():
        Notification.query.filter_by(user_id=g.current_user.id).delete()
        commit()
        return ok(message="Notifications cleared.")
