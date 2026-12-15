"""ClaimShield AI - Flask application factory."""
from __future__ import annotations

import logging
from pathlib import Path

from flask import Flask, jsonify
from flask_cors import CORS
from sqlalchemy import create_engine, text
from sqlalchemy.exc import IntegrityError
from werkzeug.exceptions import HTTPException

from .config import Config
from .extensions import db
from .utils.responses import ApiError, error as error_response

logger = logging.getLogger("claimshield")


def _configure_database(app: Flask) -> None:
    """Select MySQL when reachable, otherwise fall back to SQLite if allowed."""
    uri = (app.config.get("SQLALCHEMY_DATABASE_URI") or "").strip()

    if not uri:
        if app.config["DB_ENGINE"] == "sqlite":
            uri = Config.sqlite_uri()
            logger.warning("DB_ENGINE=sqlite. Using local SQLite database for development.")
        else:
            mysql_uri = Config.mysql_uri() + "&connect_timeout=3"
            try:
                engine = create_engine(mysql_uri, pool_pre_ping=True)
                with engine.connect() as connection:
                    connection.execute(text("SELECT 1"))
                engine.dispose()
                uri = mysql_uri
                logger.info("Connected to MySQL database '%s'.", app.config["MYSQL_DATABASE"])
            except Exception as exc:
                if not app.config["ALLOW_SQLITE_FALLBACK"]:
                    raise RuntimeError(
                        f"MySQL is not reachable and SQLite fallback is disabled: {exc}"
                    ) from exc
                uri = Config.sqlite_uri()
                app.config["DB_FALLBACK_ACTIVE"] = True
                logger.warning(
                    "MySQL is unreachable (%s). Falling back to SQLite at %s. "
                    "The API is fully functional, but MySQL is the intended database.",
                    exc,
                    uri,
                )
    else:
        app.config["DB_FALLBACK_ACTIVE"] = uri.startswith("sqlite")

    app.config["SQLALCHEMY_DATABASE_URI"] = uri


def _configure_uploads(app: Flask) -> None:
    upload_folder = Path(app.config["UPLOAD_FOLDER"]).resolve()
    upload_folder.mkdir(parents=True, exist_ok=True)
    (upload_folder / "users").mkdir(exist_ok=True)
    app.config["UPLOAD_FOLDER"] = str(upload_folder)


def _register_error_handlers(app: Flask) -> None:
    @app.errorhandler(ApiError)
    def handle_api_error(exc: ApiError):
        return error_response(exc.message, exc.status, exc.code, exc.details)

    @app.errorhandler(413)
    def handle_too_large(_exc):
        limit = app.config["MAX_CONTENT_LENGTH"] // (1024 * 1024)
        return error_response(f"Upload is too large. Maximum request size is {limit} MB.", 413, "file_too_large")

    @app.errorhandler(404)
    def handle_not_found(_exc):
        return error_response("The requested API endpoint was not found.", 404, "not_found")

    @app.errorhandler(405)
    def handle_method(_exc):
        return error_response("This HTTP method is not allowed for the endpoint.", 405, "method_not_allowed")

    @app.errorhandler(IntegrityError)
    def handle_integrity(exc: IntegrityError):
        db.session.rollback()
        logger.warning("Database integrity error: %s", exc)
        return error_response(
            "The request conflicts with existing data. Please check unique fields such as email or policy number.",
            409,
            "integrity_error",
        )

    @app.errorhandler(Exception)
    def handle_unexpected(exc: Exception):
        if isinstance(exc, HTTPException):
            return error_response(exc.description or "Request failed.", exc.code or 500, "http_error")
        db.session.rollback()
        logger.exception("Unhandled API error")
        payload = {
            "success": False,
            "message": "An unexpected server error occurred. Please try again.",
            "error": {"code": "internal_error"},
        }
        if app.debug:
            payload["error"]["details"] = str(exc)
        return jsonify(payload), 500


def create_app(config_class=Config) -> Flask:
    app = Flask(__name__)
    app.config.from_object(config_class)
    app.config.setdefault("PASSWORD_RESET_DEBUG", True)
    app.json.sort_keys = False

    _configure_database(app)
    _configure_uploads(app)
    db.init_app(app)

    origins = app.config["CORS_ORIGINS"]
    origins = [item.strip() for item in origins.split(",")] if origins else "*"
    CORS(app, resources={r"/api/*": {"origins": origins}}, allow_headers=["Content-Type", "Authorization"])

    from .routes import api_bp

    app.register_blueprint(api_bp, url_prefix="/api")

    _register_error_handlers(app)

    with app.app_context():
        from . import models  # noqa: F401  (register all tables)

        db.create_all()
        logger.info("Database ready: %s", db.engine.url.get_backend_name())

    @app.get("/")
    def index():
        return jsonify(
            {
                "success": True,
                "message": "ClaimShield AI API is running.",
                "version": "1.0.0",
                "health": "/api/health",
                "docs": "See docs/API_DOCUMENTATION.md",
            }
        )

    return app
