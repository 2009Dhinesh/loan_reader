"""User and authentication related models."""
from __future__ import annotations

from werkzeug.security import check_password_hash, generate_password_hash

from ..extensions import db
from ..utils.time_utils import iso, utcnow


class User(db.Model):
    __tablename__ = "users"

    id = db.Column(db.Integer, primary_key=True)
    full_name = db.Column(db.String(120), nullable=False)
    email = db.Column(db.String(190), nullable=False, unique=True, index=True)
    phone = db.Column(db.String(30))
    password_hash = db.Column(db.String(255), nullable=False)
    role = db.Column(db.String(20), nullable=False, default="user")
    address = db.Column(db.String(255))
    city = db.Column(db.String(80))
    state = db.Column(db.String(80))
    theme_preference = db.Column(db.String(20), nullable=False, default="dark")
    push_notifications = db.Column(db.Boolean, nullable=False, default=True)
    email_notifications = db.Column(db.Boolean, nullable=False, default=True)
    created_at = db.Column(db.DateTime(timezone=True), nullable=False, default=utcnow)
    updated_at = db.Column(db.DateTime(timezone=True), nullable=False, default=utcnow, onupdate=utcnow)

    vehicles = db.relationship(
        "Vehicle", back_populates="owner", cascade="all, delete-orphan", lazy="selectin"
    )
    policies = db.relationship(
        "InsurancePolicy", back_populates="owner", cascade="all, delete-orphan", lazy="selectin"
    )
    claims = db.relationship(
        "Claim", back_populates="owner", cascade="all, delete-orphan", lazy="selectin",
        foreign_keys="Claim.user_id",
    )
    notifications = db.relationship(
        "Notification", back_populates="user", cascade="all, delete-orphan", lazy="selectin"
    )

    # ---- password helpers -------------------------------------------------
    def set_password(self, raw_password: str) -> None:
        self.password_hash = generate_password_hash(raw_password)

    def check_password(self, raw_password: str) -> bool:
        return check_password_hash(self.password_hash, raw_password)

    # ---- serialisation ----------------------------------------------------
    def to_dict(self, include_private: bool = False) -> dict:
        data = {
            "id": self.id,
            "full_name": self.full_name,
            "email": self.email,
            "phone": self.phone,
            "role": self.role,
            "address": self.address,
            "city": self.city,
            "state": self.state,
            "theme_preference": self.theme_preference,
            "push_notifications": self.push_notifications,
            "email_notifications": self.email_notifications,
            "created_at": iso(self.created_at),
        }
        if include_private:
            data["updated_at"] = iso(self.updated_at)
        return data

    def __repr__(self) -> str:  # pragma: no cover
        return f"<User {self.email}>"
