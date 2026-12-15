"""JSON response helpers and custom exceptions."""
from __future__ import annotations

from flask import jsonify


class ApiError(Exception):
    def __init__(self, message: str, status: int = 400, code: str = "bad_request", details=None):
        super().__init__(message)
        self.message = message
        self.status = status
        self.code = code
        self.details = details


def ok(data=None, message: str = "OK", status: int = 200):
    payload = {"success": True, "message": message}
    if data is not None:
        payload["data"] = data
    return jsonify(payload), status


def created(data=None, message: str = "Created"):
    return ok(data, message, 201)


def error(message: str, status: int = 400, code: str = "bad_request", details=None):
    payload = {"success": False, "message": message, "error": {"code": code}}
    if details is not None:
        payload["error"]["details"] = details
    return jsonify(payload), status
