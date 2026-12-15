"""Claim, document, AI assessment and claim history models."""
from __future__ import annotations

from ..extensions import db
from ..utils.constants import STATUS_LABELS, STATUS_ORDER, TIMELINE_STAGES
from ..utils.time_utils import iso, utcnow


class Claim(db.Model):
    __tablename__ = "claims"

    id = db.Column(db.Integer, primary_key=True)
    claim_reference = db.Column(db.String(40), nullable=False, unique=True, index=True)
    user_id = db.Column(db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    vehicle_id = db.Column(db.Integer, db.ForeignKey("vehicles.id", ondelete="SET NULL"), nullable=True)
    policy_id = db.Column(db.Integer, db.ForeignKey("insurance_policies.id", ondelete="SET NULL"), nullable=True)

    policy_number = db.Column(db.String(80), nullable=False, index=True)
    vehicle_registration = db.Column(db.String(30), nullable=False, index=True)
    vehicle_model = db.Column(db.String(120))
    vehicle_type = db.Column(db.String(40), default="car")

    accident_date = db.Column(db.Date, nullable=False)
    accident_time = db.Column(db.Time)
    accident_location = db.Column(db.String(255), nullable=False)
    accident_description = db.Column(db.Text, nullable=False)
    accident_type = db.Column(db.String(40), default="collision")
    contact_phone = db.Column(db.String(30))
    contact_email = db.Column(db.String(190))

    status = db.Column(db.String(40), nullable=False, default="submitted", index=True)
    estimated_repair_cost = db.Column(db.Numeric(14, 2))
    risk_level = db.Column(db.String(20))
    risk_score = db.Column(db.Float)
    policy_validation = db.Column(db.JSON)
    decision_notes = db.Column(db.Text)
    decided_by = db.Column(db.String(120))
    decided_at = db.Column(db.DateTime(timezone=True))
    created_at = db.Column(db.DateTime(timezone=True), nullable=False, default=utcnow, index=True)
    updated_at = db.Column(db.DateTime(timezone=True), nullable=False, default=utcnow, onupdate=utcnow)

    owner = db.relationship("User", back_populates="claims", foreign_keys=[user_id])
    vehicle = db.relationship("Vehicle", back_populates="claims")
    policy = db.relationship("InsurancePolicy", back_populates="claims")

    documents = db.relationship(
        "ClaimDocument", back_populates="claim", cascade="all, delete-orphan", lazy="selectin",
        order_by="ClaimDocument.uploaded_at",
    )
    damage_assessments = db.relationship(
        "DamageAssessment", back_populates="claim", cascade="all, delete-orphan", lazy="selectin",
        order_by="DamageAssessment.created_at",
    )
    evidence_checks = db.relationship(
        "EvidenceCheck", back_populates="claim", cascade="all, delete-orphan", lazy="selectin",
        order_by="EvidenceCheck.created_at.desc()",
    )
    fraud_assessments = db.relationship(
        "FraudAssessment", back_populates="claim", cascade="all, delete-orphan", lazy="selectin",
        order_by="FraudAssessment.created_at.desc()",
    )
    repair_estimates = db.relationship(
        "RepairEstimate", back_populates="claim", cascade="all, delete-orphan", lazy="selectin",
        order_by="RepairEstimate.created_at.desc()",
    )
    status_history = db.relationship(
        "ClaimStatusHistory", back_populates="claim", cascade="all, delete-orphan", lazy="selectin",
        order_by="ClaimStatusHistory.created_at",
    )
    notifications = db.relationship("Notification", back_populates="claim", lazy="selectin")

    # ---- convenience ------------------------------------------------------
    @property
    def is_decided(self) -> bool:
        return self.status in {"approved", "rejected"}

    @property
    def latest_evidence(self):
        return self.evidence_checks[0] if self.evidence_checks else None

    @property
    def latest_fraud(self):
        return self.fraud_assessments[0] if self.fraud_assessments else None

    @property
    def latest_repair(self):
        return self.repair_estimates[0] if self.repair_estimates else None

    @property
    def progress_percent(self) -> int:
        if self.status in {"approved", "rejected"}:
            return 100
        index = STATUS_ORDER.get(self.status, 0)
        return int(round((index / (len(STATUS_ORDER) - 1)) * 100))

    def timeline(self) -> list[dict]:
        history = {item.status: item for item in self.status_history}
        current_index = 5 if self.is_decided else STATUS_ORDER.get(self.status, 0)
        stages = []
        for index, stage in enumerate(TIMELINE_STAGES):
            if self.is_decided and stage["key"] == "decision":
                status_key = self.status
            else:
                status_key = stage["key"]
            entry = history.get(status_key)
            if index < current_index or (self.is_decided and stage["key"] == "decision"):
                state = "completed"
            elif index == current_index:
                state = "current"
            else:
                state = "pending"
            if self.is_decided and stage["key"] == "decision":
                state = "completed"
            stages.append(
                {
                    "key": stage["key"],
                    "label": stage["label"],
                    "icon": stage["icon"],
                    "state": state,
                    "timestamp": iso(entry.created_at) if entry else (
                        iso(self.decided_at) if self.is_decided and stage["key"] == "decision" else None
                    ),
                    "note": entry.note if entry else (
                        self.decision_notes if self.is_decided and stage["key"] == "decision" else None
                    ),
                }
            )
        return stages

    def to_dict(self, include_details: bool = False) -> dict:
        latest_damage = self.damage_assessments[-1] if self.damage_assessments else None
        data = {
            "id": self.id,
            "claim_reference": self.claim_reference,
            "user_id": self.user_id,
            "vehicle_id": self.vehicle_id,
            "policy_id": self.policy_id,
            "policy_number": self.policy_number,
            "vehicle_registration": self.vehicle_registration,
            "vehicle_model": self.vehicle_model,
            "vehicle_type": self.vehicle_type,
            "accident_date": iso(self.accident_date),
            "accident_time": self.accident_time.strftime("%H:%M") if self.accident_time else None,
            "accident_location": self.accident_location,
            "accident_description": self.accident_description,
            "accident_type": self.accident_type,
            "contact_phone": self.contact_phone,
            "contact_email": self.contact_email,
            "status": self.status,
            "status_label": STATUS_LABELS.get(self.status, self.status.replace("_", " ").title()),
            "progress_percent": self.progress_percent,
            "estimated_repair_cost": float(self.estimated_repair_cost) if self.estimated_repair_cost is not None else None,
            "risk_level": self.risk_level,
            "risk_score": self.risk_score,
            "policy_validation": self.policy_validation,
            "decision_notes": self.decision_notes,
            "decided_at": iso(self.decided_at),
            "created_at": iso(self.created_at),
            "updated_at": iso(self.updated_at),
            "document_count": len(self.documents),
            "document_types": sorted({doc.doc_type for doc in self.documents}),
            "damage_categories": sorted({d.category for d in self.damage_assessments}),
            "latest_damage": latest_damage.to_dict() if latest_damage else None,
            "evidence_completeness": self.latest_evidence.completeness if self.latest_evidence else None,
        }
        if include_details:
            data.update(
                {
                    "documents": [doc.to_dict() for doc in self.documents],
                    "damage_assessments": [d.to_dict() for d in self.damage_assessments],
                    "evidence_checks": [e.to_dict() for e in self.evidence_checks],
                    "fraud_assessments": [f.to_dict() for f in self.fraud_assessments],
                    "repair_estimates": [r.to_dict() for r in self.repair_estimates],
                    "timeline": self.timeline(),
                }
            )
        return data


class ClaimDocument(db.Model):
    __tablename__ = "claim_documents"

    id = db.Column(db.Integer, primary_key=True)
    claim_id = db.Column(db.Integer, db.ForeignKey("claims.id", ondelete="CASCADE"), nullable=False, index=True)
    doc_type = db.Column(db.String(40), nullable=False)
    file_name = db.Column(db.String(255), nullable=False)
    file_path = db.Column(db.String(500), nullable=False)
    mime_type = db.Column(db.String(120))
    file_size = db.Column(db.Integer)
    ocr_text = db.Column(db.Text)
    ocr_fields = db.Column(db.JSON, default=dict)
    verification_status = db.Column(db.String(40), nullable=False, default="pending")
    readability_score = db.Column(db.Float)
    engine = db.Column(db.String(60))
    mode = db.Column(db.String(20), default="real")
    notes = db.Column(db.Text)
    uploaded_at = db.Column(db.DateTime(timezone=True), nullable=False, default=utcnow)

    claim = db.relationship("Claim", back_populates="documents")

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "claim_id": self.claim_id,
            "doc_type": self.doc_type,
            "file_name": self.file_name,
            "mime_type": self.mime_type,
            "file_size": self.file_size,
            "file_url": f"/api/documents/{self.id}/file",
            "ocr_text": self.ocr_text,
            "ocr_fields": self.ocr_fields or {},
            "verification_status": self.verification_status,
            "readability_score": self.readability_score,
            "engine": self.engine,
            "mode": self.mode,
            "notes": self.notes,
            "uploaded_at": iso(self.uploaded_at),
        }


class DamageAssessment(db.Model):
    __tablename__ = "damage_assessments"

    id = db.Column(db.Integer, primary_key=True)
    claim_id = db.Column(db.Integer, db.ForeignKey("claims.id", ondelete="CASCADE"), nullable=False, index=True)
    image_path = db.Column(db.String(500))
    category = db.Column(db.String(60), nullable=False)
    confidence = db.Column(db.Float, nullable=False, default=0.0)
    severity = db.Column(db.String(20), default="moderate")
    location = db.Column(db.String(120))
    scores = db.Column(db.JSON, default=dict)
    engine = db.Column(db.String(80))
    mode = db.Column(db.String(20), default="real")
    notes = db.Column(db.Text)
    created_at = db.Column(db.DateTime(timezone=True), nullable=False, default=utcnow)

    claim = db.relationship("Claim", back_populates="damage_assessments")

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "claim_id": self.claim_id,
            "category": self.category,
            "confidence": round(float(self.confidence or 0), 4),
            "severity": self.severity,
            "location": self.location,
            "scores": self.scores or {},
            "engine": self.engine,
            "mode": self.mode,
            "notes": self.notes,
            "image_url": f"/api/damage-assessments/{self.id}/image" if self.image_path else None,
            "created_at": iso(self.created_at),
        }


class EvidenceCheck(db.Model):
    __tablename__ = "evidence_checks"

    id = db.Column(db.Integer, primary_key=True)
    claim_id = db.Column(db.Integer, db.ForeignKey("claims.id", ondelete="CASCADE"), nullable=False, index=True)
    completeness = db.Column(db.Float, nullable=False, default=0.0)
    status = db.Column(db.String(30), nullable=False, default="incomplete")
    checklist = db.Column(db.JSON, default=list)
    missing = db.Column(db.JSON, default=list)
    actions = db.Column(db.JSON, default=list)
    mode = db.Column(db.String(20), default="rule_based")
    created_at = db.Column(db.DateTime(timezone=True), nullable=False, default=utcnow)

    claim = db.relationship("Claim", back_populates="evidence_checks")

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "claim_id": self.claim_id,
            "completeness": round(float(self.completeness or 0), 1),
            "status": self.status,
            "checklist": self.checklist or [],
            "missing": self.missing or [],
            "actions": self.actions or [],
            "mode": self.mode,
            "created_at": iso(self.created_at),
        }


class FraudAssessment(db.Model):
    __tablename__ = "fraud_assessments"

    id = db.Column(db.Integer, primary_key=True)
    claim_id = db.Column(db.Integer, db.ForeignKey("claims.id", ondelete="CASCADE"), nullable=False, index=True)
    risk_score = db.Column(db.Float, nullable=False, default=0.0)
    risk_level = db.Column(db.String(20), nullable=False, default="low")
    indicators = db.Column(db.JSON, default=list)
    model_name = db.Column(db.String(120))
    mode = db.Column(db.String(40), default="rules")
    created_at = db.Column(db.DateTime(timezone=True), nullable=False, default=utcnow)

    claim = db.relationship("Claim", back_populates="fraud_assessments")

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "claim_id": self.claim_id,
            "risk_score": round(float(self.risk_score or 0), 1),
            "risk_level": self.risk_level,
            "indicators": self.indicators or [],
            "model_name": self.model_name,
            "mode": self.mode,
            "recommendation": "Flag for manual review by a claims officer. This is not proof of fraud.",
            "created_at": iso(self.created_at),
        }


class RepairEstimate(db.Model):
    __tablename__ = "repair_estimates"

    id = db.Column(db.Integer, primary_key=True)
    claim_id = db.Column(db.Integer, db.ForeignKey("claims.id", ondelete="CASCADE"), nullable=False, index=True)
    currency = db.Column(db.String(8), default="INR")
    line_items = db.Column(db.JSON, default=list)
    subtotal = db.Column(db.Numeric(14, 2), default=0)
    labor_cost = db.Column(db.Numeric(14, 2), default=0)
    tax_amount = db.Column(db.Numeric(14, 2), default=0)
    total_amount = db.Column(db.Numeric(14, 2), default=0)
    disclaimer = db.Column(db.Text)
    mode = db.Column(db.String(40), default="configured_cost_table")
    created_at = db.Column(db.DateTime(timezone=True), nullable=False, default=utcnow)

    claim = db.relationship("Claim", back_populates="repair_estimates")

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "claim_id": self.claim_id,
            "currency": self.currency,
            "line_items": self.line_items or [],
            "subtotal": float(self.subtotal or 0),
            "labor_cost": float(self.labor_cost or 0),
            "tax_amount": float(self.tax_amount or 0),
            "total_amount": float(self.total_amount or 0),
            "disclaimer": self.disclaimer,
            "mode": self.mode,
            "created_at": iso(self.created_at),
        }


class ClaimStatusHistory(db.Model):
    __tablename__ = "claim_status_history"

    id = db.Column(db.Integer, primary_key=True)
    claim_id = db.Column(db.Integer, db.ForeignKey("claims.id", ondelete="CASCADE"), nullable=False, index=True)
    status = db.Column(db.String(40), nullable=False)
    note = db.Column(db.Text)
    actor = db.Column(db.String(120), default="system")
    created_at = db.Column(db.DateTime(timezone=True), nullable=False, default=utcnow)

    claim = db.relationship("Claim", back_populates="status_history")

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "claim_id": self.claim_id,
            "status": self.status,
            "label": STATUS_LABELS.get(self.status, self.status.replace("_", " ").title()),
            "note": self.note,
            "actor": self.actor,
            "created_at": iso(self.created_at),
        }
