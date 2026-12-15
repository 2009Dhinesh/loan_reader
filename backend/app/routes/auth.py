"""Authentication and user profile routes."""
from __future__ import annotations

import re
from datetime import datetime, timedelta, timezone

import jwt
from flask import current_app, g, request

from ..extensions import db
from ..models import User
from ..services.notification_service import notify
from ..utils.responses import ApiError, created, ok
from ..utils.security import auth_required, create_access_token
from ..utils.validators import (
    require_fields,
    sanitize,
    validate_email,
    validate_password,
    validate_phone,
)
from .helpers import commit, json_body

RESET_PURPOSE = "password_reset"


def _public_user(user: User) -> dict:
    return user.to_dict()


def _make_reset_token(user: User) -> str:
    payload = {
        "sub": str(user.id),
        "purpose": RESET_PURPOSE,
        "exp": datetime.now(timezone.utc) + timedelta(minutes=30),
    }
    return jwt.encode(payload, current_app.config["JWT_SECRET"], algorithm="HS256")


def register_routes(bp):
    @bp.post("/register")
    def register():
        payload = json_body()
        missing = require_fields(payload, ["full_name", "email", "password"])
        if missing:
            raise ApiError("Please complete all required fields.", 422, "validation_error", {"missing": missing})

        full_name = sanitize(payload.get("full_name"), 120)
        email = sanitize(payload.get("email"), 190).lower()
        phone = sanitize(payload.get("phone"), 30)
        password = str(payload.get("password") or "")

        if len(full_name.split()) < 1 or len(full_name) < 2:
            raise ApiError("Please enter your full name.", 422, "validation_error")
        if not validate_email(email):
            raise ApiError("Please enter a valid email address.", 422, "validation_error")
        if not validate_phone(phone):
            raise ApiError("Please enter a valid phone number.", 422, "validation_error")
        problems = validate_password(password)
        if problems:
            raise ApiError("Password does not meet the security requirements.", 422, "weak_password", problems)
        if User.query.filter_by(email=email).first():
            raise ApiError("An account with this email already exists. Please sign in.", 409, "email_exists")

        user = User(
            full_name=full_name,
            email=email,
            phone=phone,
            city=sanitize(payload.get("city"), 80),
            state=sanitize(payload.get("state"), 80),
        )
        user.set_password(password)
        db.session.add(user)
        db.session.flush()
        notify(
            user.id,
            "Welcome to ClaimShield AI",
            "Your account is ready. Submit your first claim and let the AI assistant guide you.",
            "success",
        )
        commit()
        token = create_access_token(user)
        return created({"token": token, "user": _public_user(user)}, "Account created successfully.")

    @bp.post("/login")
    def login():
        payload = json_body()
        email = sanitize(payload.get("email"), 190).lower()
        password = str(payload.get("password") or "")
        if not email or not password:
            raise ApiError("Email and password are required.", 422, "validation_error")
        user = User.query.filter_by(email=email).first()
        if not user or not user.check_password(password):
            raise ApiError("Incorrect email or password.", 401, "invalid_credentials")
        token = create_access_token(user)
        return ok(
            {
                "token": token,
                "user": _public_user(user),
                "expires_in_hours": current_app.config["JWT_EXPIRES_HOURS"],
            },
            "Signed in successfully.",
        )

    @bp.get("/me")
    @auth_required
    def me():
        return ok({"user": g.current_user.to_dict()})

    @bp.put("/profile")
    @auth_required
    def update_profile():
        user = g.current_user
        payload = json_body()
        if "full_name" in payload:
            full_name = sanitize(payload.get("full_name"), 120)
            if not full_name or len(full_name) < 2:
                raise ApiError("Full name is required.", 422, "validation_error")
            user.full_name = full_name
        if "phone" in payload:
            phone = sanitize(payload.get("phone"), 30)
            if not validate_phone(phone):
                raise ApiError("Please enter a valid phone number.", 422, "validation_error")
            user.phone = phone
        for field in ["address", "city", "state"]:
            if field in payload:
                setattr(user, field, sanitize(payload.get(field), 255))
        if "theme_preference" in payload:
            theme = str(payload.get("theme_preference", "dark")).lower()
            if theme not in {"dark", "light", "system"}:
                raise ApiError("Theme must be dark, light or system.", 422, "validation_error")
            user.theme_preference = theme
        if "push_notifications" in payload:
            user.push_notifications = bool(payload.get("push_notifications"))
        if "email_notifications" in payload:
            user.email_notifications = bool(payload.get("email_notifications"))
        commit()
        return ok({"user": user.to_dict()}, "Profile updated.")

    @bp.post("/change-password")
    @auth_required
    def change_password():
        user = g.current_user
        payload = json_body()
        current = str(payload.get("current_password") or "")
        new = str(payload.get("new_password") or "")
        if not user.check_password(current):
            raise ApiError("Your current password is incorrect.", 401, "invalid_password")
        problems = validate_password(new)
        if problems:
            raise ApiError("New password does not meet requirements.", 422, "weak_password", problems)
        if current == new:
            raise ApiError("New password must be different from the current password.", 422, "validation_error")
        user.set_password(new)
        notify(user.id, "Password changed", "Your account password was changed successfully.", "success")
        commit()
        return ok(message="Password changed successfully. Please keep it safe.")

    @bp.post("/forgot-password")
    def forgot_password():
        payload = json_body()
        email = sanitize(payload.get("email"), 190).lower()
        if not validate_email(email):
            raise ApiError("Please enter a valid email address.", 422, "validation_error")
        user = User.query.filter_by(email=email).first()
        response = {
            "message": "If this email is registered, a reset instruction has been generated.",
        }
        # A real deployment should email this token. For the academic demo the
        # token is returned and clearly labelled so the reset flow is testable.
        if user and current_app.config.get("PASSWORD_RESET_DEBUG", True):
            token = _make_reset_token(user)
            response["reset_token"] = token
            response["demo_note"] = (
                "Development mode: use this token in the Reset Password screen. "
                "Production deployments must deliver it by email and disable PASSWORD_RESET_DEBUG."
            )
            current_app.logger.info("Password reset token generated for %s", email)
        return ok(response)

    @bp.post("/reset-password")
    def reset_password():
        payload = json_body()
        token = str(payload.get("reset_token") or payload.get("token") or "").strip()
        new = str(payload.get("new_password") or "")
        if not token:
            raise ApiError("Reset token is required.", 422, "validation_error")
        try:
            decoded = jwt.decode(token, current_app.config["JWT_SECRET"], algorithms=["HS256"])
        except jwt.ExpiredSignatureError as exc:
            raise ApiError("This reset token has expired.", 401, "token_expired") from exc
        except jwt.InvalidTokenError as exc:
            raise ApiError("Invalid reset token.", 401, "invalid_token") from exc
        if decoded.get("purpose") != RESET_PURPOSE:
            raise ApiError("Invalid reset token.", 401, "invalid_token")
        user = db.session.get(User, int(decoded["sub"]))
        if not user:
            raise ApiError("Account not found.", 404, "unknown_user")
        problems = validate_password(new)
        if problems:
            raise ApiError("Password does not meet requirements.", 422, "weak_password", problems)
        user.set_password(new)
        notify(user.id, "Password reset", "Your password was reset using a recovery token.", "warning")
        commit()
        return ok(message="Password reset successfully. You can now sign in.")

    @bp.post("/logout")
    @auth_required
    def logout():
        # JWTs are stateless; the client discards the token. The endpoint exists
        # so the app can confirm logout and clear server-side notifications.
        return ok(message="Signed out successfully.")
