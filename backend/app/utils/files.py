"""Secure file upload helpers."""
from __future__ import annotations

import os
import uuid
from pathlib import Path

from flask import current_app
from werkzeug.utils import secure_filename

from .responses import ApiError

IMAGE_MIME = {"image/jpeg", "image/png", "image/webp"}
PDF_MIME = {"application/pdf"}


def _extension(filename: str) -> str:
    return filename.rsplit(".", 1)[-1].lower() if "." in filename else ""


def _validate_content(file_storage, extension: str) -> None:
    stream = file_storage.stream
    position = stream.tell()
    stream.seek(0)
    head = stream.read(12)
    stream.seek(position)

    if extension == "pdf":
        if not head.startswith(b"%PDF"):
            raise ApiError("The uploaded file is not a valid PDF document.", 400, "invalid_file")
        return

    try:
        from PIL import Image

        stream.seek(0)
        image = Image.open(stream)
        image.verify()
        if image.format and image.format.lower() not in {"jpeg", "png", "webp"}:
            raise ApiError("Unsupported image format.", 400, "invalid_file")
        stream.seek(0)
    except ApiError:
        raise
    except Exception as exc:
        raise ApiError("The uploaded file is not a valid image.", 400, "invalid_file") from exc


def save_upload(file_storage, relative_dir: str, allowed_extensions=None) -> dict:
    if file_storage is None or not file_storage.filename:
        raise ApiError("No file was provided.", 400, "file_missing")

    allowed = allowed_extensions or current_app.config["ALLOWED_DOCUMENT_EXTENSIONS"]
    extension = _extension(file_storage.filename)
    if extension not in allowed:
        raise ApiError(
            f"File type '.{extension}' is not allowed. Allowed: {', '.join(sorted(allowed))}.",
            400,
            "invalid_file_type",
        )

    _validate_content(file_storage, extension)

    file_storage.stream.seek(0, os.SEEK_END)
    size = file_storage.stream.tell()
    file_storage.stream.seek(0)
    max_size = current_app.config["MAX_CONTENT_LENGTH"]
    if size <= 0:
        raise ApiError("The uploaded file is empty.", 400, "empty_file")
    if size > max_size:
        raise ApiError(
            f"File is too large ({size / 1024 / 1024:.1f} MB). Maximum is "
            f"{max_size / 1024 / 1024:.0f} MB.",
            413,
            "file_too_large",
        )

    upload_root = Path(current_app.config["UPLOAD_FOLDER"]).resolve()
    target_dir = (upload_root / relative_dir).resolve()
    if upload_root not in target_dir.parents and target_dir != upload_root:
        raise ApiError("Invalid upload destination.", 400, "invalid_path")
    target_dir.mkdir(parents=True, exist_ok=True)

    original = secure_filename(file_storage.filename) or f"upload.{extension}"
    unique_name = f"{uuid.uuid4().hex}_{original}"
    absolute_path = target_dir / unique_name
    file_storage.save(absolute_path)

    return {
        "file_name": original,
        "stored_name": unique_name,
        "relative_path": absolute_path.relative_to(upload_root).as_posix(),
        "absolute_path": str(absolute_path),
        "size": size,
        "mime_type": file_storage.mimetype or "application/octet-stream",
        "extension": extension,
    }


def resolve_upload(relative_path: str) -> Path:
    root = Path(current_app.config["UPLOAD_FOLDER"]).resolve()
    candidate = (root / relative_path).resolve()
    if root not in candidate.parents and candidate != root:
        raise ApiError("Invalid file path.", 400, "invalid_path")
    if not candidate.exists():
        raise ApiError("File not found on the server.", 404, "file_not_found")
    return candidate


def delete_upload(relative_path: str) -> None:
    try:
        resolve_upload(relative_path).unlink(missing_ok=True)
    except ApiError:
        pass
