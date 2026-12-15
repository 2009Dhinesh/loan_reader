"""Insurance policy model."""
from __future__ import annotations

from ..extensions import db
from ..utils.time_utils import iso, utcnow


class InsurancePolicy(db.Model):
    __tablename__ = "insurance_policies"

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    vehicle_id = db.Column(db.Integer, db.ForeignKey("vehicles.id", ondelete="SET NULL"), nullable=True, index=True)
    policy_number = db.Column(db.String(80), nullable=False, unique=True, index=True)
    insurer_name = db.Column(db.String(120))
    policy_type = db.Column(db.String(60), default="comprehensive")
    start_date = db.Column(db.Date)
    end_date = db.Column(db.Date)
    coverage_amount = db.Column(db.Numeric(14, 2))
    deductible = db.Column(db.Numeric(12, 2), default=0)
    status = db.Column(db.String(30), nullable=False, default="active")
    coverage_details = db.Column(db.JSON, default=dict)
    created_at = db.Column(db.DateTime(timezone=True), nullable=False, default=utcnow)
    updated_at = db.Column(db.DateTime(timezone=True), nullable=False, default=utcnow, onupdate=utcnow)

    owner = db.relationship("User", back_populates="policies")
    vehicle = db.relationship("Vehicle", back_populates="policies")
    claims = db.relationship("Claim", back_populates="policy", lazy="selectin")

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "user_id": self.user_id,
            "vehicle_id": self.vehicle_id,
            "policy_number": self.policy_number,
            "insurer_name": self.insurer_name,
            "policy_type": self.policy_type,
            "start_date": iso(self.start_date),
            "end_date": iso(self.end_date),
            "coverage_amount": float(self.coverage_amount) if self.coverage_amount is not None else None,
            "deductible": float(self.deductible) if self.deductible is not None else 0.0,
            "status": self.status,
            "coverage_details": self.coverage_details or {},
            "created_at": iso(self.created_at),
        }
