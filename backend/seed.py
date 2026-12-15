"""Seed the ClaimShield database with a demo account, vehicles, policies and claims.

Usage:
    cd backend
    .venv\\Scripts\\python seed.py            (Windows)
    python seed.py                            (macOS/Linux)

Demo credentials:
    email:    demo@claimshield.ai
    password: Demo@1234
"""
from __future__ import annotations

from datetime import date, datetime, time, timedelta, timezone

from app import create_app
from app.extensions import db
from app.models import (
    Claim,
    ClaimDocument,
    ClaimStatusHistory,
    EvidenceCheck,
    InsurancePolicy,
    Notification,
    RepairEstimate,
    User,
    Vehicle,
)


def _claim_reference(index: int, when: date) -> str:
    return f"CLM-{when.strftime('%Y%m%d')}-{index:04d}"


def seed():
    app = create_app()
    with app.app_context():
        if User.query.filter_by(email="demo@claimshield.ai").first():
            print("Demo account already exists. Nothing to do.")
            return

        user = User(
            full_name="Aarav Sharma",
            email="demo@claimshield.ai",
            phone="+91 98765 43210",
            address="14 Marine Drive",
            city="Mumbai",
            state="Maharashtra",
        )
        user.set_password("Demo@1234")
        db.session.add(user)
        db.session.flush()

        vehicle = Vehicle(
            user_id=user.id,
            registration_number="MH12AB1234",
            make="Hyundai",
            model="Creta SX",
            vehicle_type="suv",
            manufacture_year=2022,
            color="Titan Grey",
        )
        second_vehicle = Vehicle(
            user_id=user.id,
            registration_number="MH02CD5678",
            make="Honda",
            model="City ZX",
            vehicle_type="car",
            manufacture_year=2020,
            color="Radiant Red",
        )
        db.session.add_all([vehicle, second_vehicle])
        db.session.flush()

        policy = InsurancePolicy(
            user_id=user.id,
            vehicle_id=vehicle.id,
            policy_number="POL-2026-MH-77881",
            insurer_name="Bharat Shield Insurance",
            policy_type="comprehensive",
            start_date=date.today() - timedelta(days=210),
            end_date=date.today() + timedelta(days=155),
            coverage_amount=850000,
            deductible=1000,
            status="active",
            coverage_details={"own_damage": True, "third_party": True, "zero_depreciation": True},
        )
        second_policy = InsurancePolicy(
            user_id=user.id,
            vehicle_id=second_vehicle.id,
            policy_number="POL-2026-MH-99042",
            insurer_name="Bharat Shield Insurance",
            policy_type="third_party",
            start_date=date.today() - timedelta(days=400),
            end_date=date.today() - timedelta(days=35),
            coverage_amount=300000,
            deductible=0,
            status="expired",
        )
        db.session.add_all([policy, second_policy])
        db.session.flush()

        # 1. Approved historical claim -------------------------------------
        approved_date = date.today() - timedelta(days=95)
        approved = Claim(
            claim_reference=_claim_reference(1, approved_date),
            user_id=user.id,
            vehicle_id=vehicle.id,
            policy_id=policy.id,
            policy_number=policy.policy_number,
            vehicle_registration=vehicle.registration_number,
            vehicle_model="Creta SX",
            vehicle_type="suv",
            accident_date=approved_date - timedelta(days=2),
            accident_time=time(18, 40),
            accident_location="Western Express Highway, Andheri East, Mumbai",
            accident_description="Rear bumper and tailgate dented in slow-moving traffic near Andheri flyover.",
            accident_type="collision",
            contact_phone=user.phone,
            contact_email=user.email,
            status="approved",
            estimated_repair_cost=24500,
            risk_level="low",
            risk_score=12.0,
            decision_notes="Surveyor confirmed bumper repair and paint. Approved as per policy.",
            decided_at=datetime.now(timezone.utc) - timedelta(days=82),
            created_at=datetime.now(timezone.utc) - timedelta(days=93),
            policy_validation={"status": "valid", "summary": "Policy valid on accident date.", "valid": True},
        )
        db.session.add(approved)
        db.session.flush()
        db.session.add_all(
            [
                ClaimStatusHistory(claim_id=approved.id, status="submitted", note="Claim submitted.", actor=user.full_name, created_at=datetime.now(timezone.utc) - timedelta(days=93)),
                ClaimStatusHistory(claim_id=approved.id, status="documents_verification", note="Documents verified.", actor="system", created_at=datetime.now(timezone.utc) - timedelta(days=92)),
                ClaimStatusHistory(claim_id=approved.id, status="ai_assessment", note="Damage assessed.", actor="AI pipeline", created_at=datetime.now(timezone.utc) - timedelta(days=91)),
                ClaimStatusHistory(claim_id=approved.id, status="evidence_verification", note="Evidence complete.", actor="AI engine", created_at=datetime.now(timezone.utc) - timedelta(days=90)),
                ClaimStatusHistory(claim_id=approved.id, status="under_review", note="Sent to claims officer.", actor="AI pipeline", created_at=datetime.now(timezone.utc) - timedelta(days=88)),
                ClaimStatusHistory(claim_id=approved.id, status="approved", note="Approved after survey.", actor="Claims Officer", created_at=datetime.now(timezone.utc) - timedelta(days=82)),
            ]
        )

        # 2. Active claim under review --------------------------------------
        active_date = date.today() - timedelta(days=6)
        active = Claim(
            claim_reference=_claim_reference(2, active_date),
            user_id=user.id,
            vehicle_id=vehicle.id,
            policy_id=policy.id,
            policy_number=policy.policy_number,
            vehicle_registration=vehicle.registration_number,
            vehicle_model="Creta SX",
            vehicle_type="suv",
            accident_date=active_date - timedelta(days=1),
            accident_time=time(9, 15),
            accident_location="Sion-Panvel Highway, Navi Mumbai",
            accident_description="Side scrape with a divider while avoiding a two-wheeler. Front-left door and fender scratched.",
            accident_type="scrape",
            contact_phone=user.phone,
            contact_email=user.email,
            status="under_review",
            estimated_repair_cost=18600,
            risk_level="medium",
            risk_score=48.0,
            policy_validation={"status": "valid", "summary": "Policy valid on accident date.", "valid": True},
            created_at=datetime.now(timezone.utc) - timedelta(days=5),
        )
        db.session.add(active)
        db.session.flush()
        db.session.add_all(
            [
                ClaimStatusHistory(claim_id=active.id, status="submitted", note="Claim submitted.", actor=user.full_name, created_at=datetime.now(timezone.utc) - timedelta(days=5)),
                ClaimStatusHistory(claim_id=active.id, status="documents_verification", note="Documents uploaded.", actor=user.full_name, created_at=datetime.now(timezone.utc) - timedelta(days=5, hours=2)),
                ClaimStatusHistory(claim_id=active.id, status="ai_assessment", note="AI analysed 2 images.", actor="AI engine", created_at=datetime.now(timezone.utc) - timedelta(days=4)),
                ClaimStatusHistory(claim_id=active.id, status="evidence_verification", note="Evidence 86% complete.", actor="AI engine", created_at=datetime.now(timezone.utc) - timedelta(days=3)),
                ClaimStatusHistory(claim_id=active.id, status="under_review", note="AI pipeline completed; awaiting officer.", actor="AI pipeline", created_at=datetime.now(timezone.utc) - timedelta(days=3)),
            ]
        )
        db.session.add(
            EvidenceCheck(
                claim_id=active.id,
                completeness=86.0,
                status="partial",
                checklist=[
                    {"key": "doc_rc", "label": "Vehicle Registration Certificate", "state": "complete", "detail": "Uploaded.", "category": "documents", "weight": 14},
                    {"key": "doc_driving_licence", "label": "Driving Licence", "state": "complete", "detail": "Uploaded.", "category": "documents", "weight": 14},
                    {"key": "doc_insurance_policy", "label": "Insurance Policy", "state": "complete", "detail": "Uploaded.", "category": "documents", "weight": 14},
                    {"key": "damage_photos", "label": "Damage photographs", "state": "complete", "detail": "2 photographs.", "category": "photos", "weight": 10},
                    {"key": "accident_info", "label": "Accident information", "state": "complete", "detail": "Recorded.", "category": "information", "weight": 12},
                    {"key": "supporting_evidence", "label": "Supporting evidence", "state": "warning", "detail": "No FIR attached.", "category": "supporting", "weight": 6},
                ],
                missing=[],
                actions=["Attach a repair invoice or FIR if available."],
            )
        )
        db.session.add(
            RepairEstimate(
                claim_id=active.id,
                currency="INR",
                line_items=[
                    {"category": "scratch", "label": "Scratch / paint damage", "severity": "moderate", "amount": 10650, "range_low": 6800, "range_high": 14500},
                    {"category": "dent", "label": "Dent / panel deformation", "severity": "minor", "amount": 5360, "range_low": 4500, "range_high": 9000},
                ],
                subtotal=16010,
                labor_cost=2881.8,
                tax_amount=3400.52,
                total_amount=22292.32,
                disclaimer="Indicative AI estimate only. Not an insurance settlement.",
                created_at=datetime.now(timezone.utc) - timedelta(days=3),
            )
        )

        # 3. New claim, documents pending -----------------------------------
        new_date = date.today() - timedelta(days=1)
        pending = Claim(
            claim_reference=_claim_reference(3, new_date),
            user_id=user.id,
            vehicle_id=second_vehicle.id,
            policy_id=second_policy.id,
            policy_number=second_policy.policy_number,
            vehicle_registration=second_vehicle.registration_number,
            vehicle_model="City ZX",
            vehicle_type="car",
            accident_date=new_date,
            accident_time=time(21, 30),
            accident_location="Powai Lake Road, Mumbai",
            accident_description="Minor parking-lot scrape on the rear-left quarter panel. No injuries.",
            accident_type="scrape",
            contact_phone=user.phone,
            contact_email=user.email,
            status="submitted",
            created_at=datetime.now(timezone.utc) - timedelta(hours=18),
        )
        db.session.add(pending)
        db.session.flush()
        db.session.add(
            ClaimStatusHistory(
                claim_id=pending.id,
                status="submitted",
                note="Claim submitted.",
                actor=user.full_name,
                created_at=datetime.now(timezone.utc) - timedelta(hours=18),
            )
        )

        db.session.add_all(
            [
                Notification(user_id=user.id, claim_id=active.id, title="Claim under review", message=f"{active.claim_reference} is now with a claims officer.", type="info", created_at=datetime.now(timezone.utc) - timedelta(days=3)),
                Notification(user_id=user.id, claim_id=pending.id, title="Missing documents", message=f"{pending.claim_reference}: upload RC, licence, policy and damage photographs.", type="warning", created_at=datetime.now(timezone.utc) - timedelta(hours=17)),
                Notification(user_id=user.id, claim_id=approved.id, title="Claim approved", message=f"{approved.claim_reference} was approved after survey.", type="success", is_read=True, created_at=datetime.now(timezone.utc) - timedelta(days=82)),
            ]
        )
        db.session.commit()
        print("Seeded demo account: demo@claimshield.ai / Demo@1234")
        print(f"Claims: {approved.claim_reference}, {active.claim_reference}, {pending.claim_reference}")


if __name__ == "__main__":
    seed()
