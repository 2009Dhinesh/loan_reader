"""Input validation helpers used by the routes."""
from __future__ import annotations

import re

EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[A-Za-z]{2,}$")
PHONE_RE = re.compile(r"^\+?[0-9][0-9\s\-()]{6,19}$")
REGISTRATION_RE = re.compile(r"^[A-Za-z0-9\- ]{4,20}$")
POLICY_RE = re.compile(r"^[A-Za-z0-9\-/]{3,80}$")


def sanitize(value, max_length: int = 500):
    if value is None:
        return None
    text = str(value).replace("\x00", "").strip()
    text = re.sub(r"[\r\n\t]+", " ", text)
    return text[:max_length]


def validate_email(email: str) -> bool:
    return bool(email and EMAIL_RE.match(email.strip()))


def validate_password(password: str) -> list[str]:
    problems = []
    if not password or len(password) < 8:
        problems.append("Password must be at least 8 characters long.")
    if not re.search(r"[A-Z]", password or ""):
        problems.append("Password must contain an uppercase letter.")
    if not re.search(r"[a-z]", password or ""):
        problems.append("Password must contain a lowercase letter.")
    if not re.search(r"[0-9]", password or ""):
        problems.append("Password must contain a number.")
    return problems


def validate_phone(phone: str) -> bool:
    if not phone:
        return True
    return bool(PHONE_RE.match(phone.strip()))


def validate_registration(value: str) -> bool:
    return bool(value and REGISTRATION_RE.match(value.strip()))


def validate_policy_number(value: str) -> bool:
    return bool(value and POLICY_RE.match(value.strip()))


def require_fields(payload: dict, fields: list[str]) -> list[str]:
    missing = []
    for field in fields:
        value = payload.get(field)
        if value is None or (isinstance(value, str) and not value.strip()):
            missing.append(field)
    return missing
