"""Application configuration.

Every secret/connection setting is read from the environment (see .env.example).
The API tries MySQL first and falls back to SQLite only when explicitly allowed,
so the academic demo still runs on a machine without a MySQL server while the
production/README instructions remain MySQL-based.
"""
from __future__ import annotations

import os
from pathlib import Path

from dotenv import load_dotenv

BASE_DIR = Path(__file__).resolve().parent.parent
load_dotenv(BASE_DIR / ".env")


def _bool(name: str, default: str = "false") -> bool:
    return os.getenv(name, default).strip().lower() in {"1", "true", "yes", "on"}


class Config:
    # ---- Core -------------------------------------------------------------
    SECRET_KEY = os.getenv("SECRET_KEY", "dev-secret-change-me-in-production")
    JWT_SECRET = os.getenv("JWT_SECRET", SECRET_KEY)
    JWT_EXPIRES_HOURS = int(os.getenv("JWT_EXPIRES_HOURS", "72"))
    JSON_SORT_KEYS = False
    PROPAGATE_EXCEPTIONS = False

    # ---- Database ---------------------------------------------------------
    DB_ENGINE = os.getenv("DB_ENGINE", "mysql").strip().lower()
    MYSQL_HOST = os.getenv("MYSQL_HOST", "127.0.0.1")
    MYSQL_PORT = os.getenv("MYSQL_PORT", "3306")
    MYSQL_USER = os.getenv("MYSQL_USER", "root")
    MYSQL_PASSWORD = os.getenv("MYSQL_PASSWORD", "")
    MYSQL_DATABASE = os.getenv("MYSQL_DATABASE", "claimshield")
    MYSQL_CHARSET = os.getenv("MYSQL_CHARSET", "utf8mb4")
    ALLOW_SQLITE_FALLBACK = _bool("ALLOW_SQLITE_FALLBACK", "true")

    # Railway/Heroku style URLs use "mysql://"; SQLAlchemy needs the PyMySQL driver.
    SQLALCHEMY_DATABASE_URI = (
        os.getenv("DATABASE_URL", "").strip().replace("mysql://", "mysql+pymysql://", 1)
        if os.getenv("DATABASE_URL", "").strip().startswith("mysql://")
        else os.getenv("DATABASE_URL", "").strip()
    )
    SQLALCHEMY_TRACK_MODIFICATIONS = False
    SQLALCHEMY_ENGINE_OPTIONS = {"pool_pre_ping": True, "pool_recycle": 280}
    DB_FALLBACK_ACTIVE = False

    # ---- Uploads ----------------------------------------------------------
    MAX_CONTENT_LENGTH = int(os.getenv("MAX_UPLOAD_MB", "20")) * 1024 * 1024
    UPLOAD_FOLDER = os.getenv("UPLOAD_FOLDER", str(BASE_DIR / "uploads"))
    ALLOWED_DOCUMENT_EXTENSIONS = {"png", "jpg", "jpeg", "webp", "pdf"}
    ALLOWED_IMAGE_EXTENSIONS = {"png", "jpg", "jpeg", "webp"}
    MAX_FILES_PER_REQUEST = 8

    # ---- AI ---------------------------------------------------------------
    AI_DEMO_MODE = os.getenv("AI_DEMO_MODE", "auto").strip().lower()
    TESSERACT_CMD = os.getenv("TESSERACT_CMD", "").strip()
    DAMAGE_MODEL_PATH = os.getenv(
        "DAMAGE_MODEL_PATH", str(BASE_DIR.parent / "ml_models" / "damage_detection" / "damage_model.keras")
    )
    DAMAGE_LABELS_PATH = os.getenv(
        "DAMAGE_LABELS_PATH", str(BASE_DIR.parent / "ml_models" / "damage_detection" / "labels.json")
    )
    FRAUD_MODEL_PATH = os.getenv(
        "FRAUD_MODEL_PATH", str(BASE_DIR.parent / "ml_models" / "fraud_detection" / "fraud_model.joblib")
    )
    REPAIR_COST_TABLE_PATH = os.getenv(
        "REPAIR_COST_TABLE_PATH", str(BASE_DIR / "config" / "repair_costs.json")
    )
    POLICY_GRACE_DAYS = int(os.getenv("POLICY_GRACE_DAYS", "0"))
    CURRENCY = os.getenv("CURRENCY", "INR")

    # ---- Misc -------------------------------------------------------------
    CORS_ORIGINS = os.getenv("CORS_ORIGINS", "*")
    # Password reset tokens are returned in the API response for the academic
    # demo. Disable in production and deliver them via email instead.
    PASSWORD_RESET_DEBUG = _bool("PASSWORD_RESET_DEBUG", "true")
    DEMO_EMAIL = os.getenv("DEMO_EMAIL", "demo@claimshield.ai")
    DEMO_PASSWORD = os.getenv("DEMO_PASSWORD", "Demo@1234")

    @classmethod
    def mysql_uri(cls) -> str:
        from urllib.parse import quote_plus

        return (
            f"mysql+pymysql://{quote_plus(cls.MYSQL_USER)}:{quote_plus(cls.MYSQL_PASSWORD)}"
            f"@{cls.MYSQL_HOST}:{cls.MYSQL_PORT}/{cls.MYSQL_DATABASE}?charset={cls.MYSQL_CHARSET}"
        )

    @classmethod
    def sqlite_uri(cls) -> str:
        instance = BASE_DIR / "instance"
        instance.mkdir(parents=True, exist_ok=True)
        return f"sqlite:///{(instance / 'claimshield.db').as_posix()}"
