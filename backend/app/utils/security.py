"""JWT authentication helpers and route decorators."""
from __future__ import annotations

import functools
from datetime import datetime, timedelta, timezone

import jwt
from flask import current_app, g, request

from ..extensions import db
from ..models import User
from .responses import ApiError


def create_access_token(user: User) -> str:
    now = datetime.now(timezone.utc)
    payload = {
        "sub": str(user.id),
        "email": user.email,
        "role": user.role,
        "iat": now,
        "exp": now + timedelta(hours=current_app.config["JWT_EXPIRES_HOURS"]),
    }
    return jwt.encode(payload, current_app.config["JWT_SECRET"], algorithm="HS256")


def decode_access_token(token: str) -> dict:
    try:
        return jwt.decode(token, current_app.config["JWT_SECRET"], algorithms=["HS256"])
    except jwt.ExpiredSignatureError as exc:
        raise ApiError("Your session has expired. Please sign in again.", 401, "token_expired") from exc
    except jwt.InvalidTokenError as exc:
        raise ApiError("Invalid authentication token.", 401, "invalid_token") from exc


def _extract_token() -> str:
    header = request.headers.get("Authorization", "")
    if header.lower().startswith("bearer "):
        return header[7:].strip()
    token = request.args.get("token")
    if token:
        return token
    raise ApiError("Authentication required. Please sign in.", 401, "authentication_required")


def auth_required(fn):
    @functools.wraps(fn)
    def wrapper(*args, **kwargs):
        payload = decode_access_token(_extract_token())
        user = db.session.get(User, int(payload["sub"]))
        if not user:
            raise ApiError("User account no longer exists.", 401, "unknown_user")
        g.current_user = user
        g.jwt_payload = payload
        return fn(*args, **kwargs)

    return wrapper


def admin_required(fn):
    @functools.wraps(fn)
    @auth_required
    def wrapper(*args, **kwargs):
        if g.current_user.role != "admin":
            raise ApiError("Administrator access is required.", 403, "forbidden")
        return fn(*args, **kwargs)

    return wrapper


def current_user() -> User:
    user = getattr(g, "current_user", None)
    if user is None:
        raise ApiError("Authentication required. Please sign in.", 401, "authentication_required")
    return user
