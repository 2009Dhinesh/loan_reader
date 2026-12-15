"""Model package - importing every model registers it with SQLAlchemy."""
from .claim import (  # noqa: F401
    Claim,
    ClaimDocument,
    ClaimStatusHistory,
    DamageAssessment,
    EvidenceCheck,
    FraudAssessment,
    RepairEstimate,
)
from .notification import Notification  # noqa: F401
from .policy import InsurancePolicy  # noqa: F401
from .user import User  # noqa: F401
from .vehicle import Vehicle  # noqa: F401

__all__ = [
    "User",
    "Vehicle",
    "InsurancePolicy",
    "Claim",
    "ClaimDocument",
    "DamageAssessment",
    "EvidenceCheck",
    "FraudAssessment",
    "RepairEstimate",
    "ClaimStatusHistory",
    "Notification",
]
