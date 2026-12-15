"""Vehicle model."""
from __future__ import annotations

from ..extensions import db
from ..utils.time_utils import iso, utcnow


class Vehicle(db.Model):
    __tablename__ = "vehicles"
    __table_args__ = (
        db.UniqueConstraint("user_id", "registration_number", name="uq_vehicle_user_registration"),
    )

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    registration_number = db.Column(db.String(30), nullable=False, index=True)
    make = db.Column(db.String(80))
    model = db.Column(db.String(80))
    vehicle_type = db.Column(db.String(40), default="car")
    manufacture_year = db.Column(db.Integer)
    color = db.Column(db.String(40))
    created_at = db.Column(db.DateTime(timezone=True), nullable=False, default=utcnow)
    updated_at = db.Column(db.DateTime(timezone=True), nullable=False, default=utcnow, onupdate=utcnow)

    owner = db.relationship("User", back_populates="vehicles")
    policies = db.relationship("InsurancePolicy", back_populates="vehicle", lazy="selectin")
    claims = db.relationship("Claim", back_populates="vehicle", lazy="selectin")

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "user_id": self.user_id,
            "registration_number": self.registration_number,
            "make": self.make,
            "model": self.model,
            "vehicle_type": self.vehicle_type,
            "manufacture_year": self.manufacture_year,
            "color": self.color,
            "display_name": " ".join(filter(None, [self.make, self.model])) or self.registration_number,
            "created_at": iso(self.created_at),
        }
