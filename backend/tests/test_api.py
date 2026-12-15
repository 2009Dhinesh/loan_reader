"""End-to-end API integration tests.

Run:
    cd backend
    .venv\\Scripts\\python -m pytest tests -v
"""
from __future__ import annotations

import io
import os
import tempfile
from datetime import date, timedelta

import pytest
from PIL import Image, ImageDraw

from app import create_app
from app.config import Config
from app.extensions import db


TEST_DB_PATH = os.path.join(tempfile.mkdtemp(prefix="claimshield-test-db-"), "test.db")


class TestConfig(Config):
    TESTING = True
    DB_ENGINE = "sqlite"
    SQLALCHEMY_DATABASE_URI = f"sqlite:///{TEST_DB_PATH.replace(os.sep, '/')}"
    ALLOW_SQLITE_FALLBACK = True
    AI_DEMO_MODE = "true"
    PASSWORD_RESET_DEBUG = True
    UPLOAD_FOLDER = tempfile.mkdtemp(prefix="claimshield-test-uploads-")
    JWT_SECRET = "test-secret"
    SECRET_KEY = "test-secret"


@pytest.fixture()
def app():
    application = create_app(TestConfig)
    with application.app_context():
        db.drop_all()
        db.create_all()
        yield application
        db.session.remove()
        db.drop_all()


@pytest.fixture()
def client(app):
    return app.test_client()


def make_png(label: str = "DOCUMENT", size=(900, 600), noisy=False) -> bytes:
    image = Image.new("RGB", size, "white")
    draw = ImageDraw.Draw(image)
    draw.text((40, 40), label, fill="black")
    draw.text((40, 100), "Name: Aarav Sharma", fill="black")
    draw.text((40, 160), "Registration: MH12AB1234", fill="black")
    draw.text((40, 220), "Policy Number: POL-2026-MH-77881", fill="black")
    draw.text((40, 280), "Valid From: 01/01/2026", fill="black")
    draw.text((40, 340), "Valid To: 31/12/2026", fill="black")
    if noisy:
        for x in range(0, 900, 9):
            for y in range(0, 600, 11):
                if (x // 9 + y // 11) % 3 == 0:
                    draw.rectangle([x, y, x + 6, y + 7], fill=(20 + (x % 200), 30, 40))
    buffer = io.BytesIO()
    image.save(buffer, format="PNG")
    return buffer.getvalue()


def register_and_login(client, email="student@example.com"):
    response = client.post(
        "/api/register",
        json={
            "full_name": "Test Student",
            "email": email,
            "phone": "+91 90000 11111",
            "password": "Strong@123",
        },
    )
    assert response.status_code == 201, response.get_json()
    token = response.get_json()["data"]["token"]
    return {"Authorization": f"Bearer {token}"}


def create_policy_and_claim(client, headers):
    vehicle = client.post(
        "/api/vehicles",
        json={
            "registration_number": "MH12AB1234",
            "make": "Hyundai",
            "model": "Creta",
            "vehicle_type": "suv",
            "manufacture_year": 2022,
        },
        headers=headers,
    )
    assert vehicle.status_code == 201, vehicle.get_json()
    vehicle_id = vehicle.get_json()["data"]["vehicle"]["id"]

    policy = client.post(
        "/api/policies",
        json={
            "policy_number": "POL-2026-MH-77881",
            "vehicle_id": vehicle_id,
            "insurer_name": "Test Insurance",
            "policy_type": "comprehensive",
            "start_date": (date.today() - timedelta(days=100)).isoformat(),
            "end_date": (date.today() + timedelta(days=200)).isoformat(),
            "coverage_amount": 800000,
            "status": "active",
        },
        headers=headers,
    )
    assert policy.status_code == 201, policy.get_json()

    claim = client.post(
        "/api/claims",
        json={
            "policy_number": "POL-2026-MH-77881",
            "vehicle_registration": "MH12AB1234",
            "vehicle_model": "Creta",
            "vehicle_type": "suv",
            "accident_date": (date.today() - timedelta(days=2)).isoformat(),
            "accident_time": "18:30",
            "accident_location": "Mumbai Western Express Highway",
            "accident_description": "Front bumper and left fender dented in a low-speed collision.",
            "accident_type": "collision",
            "contact_phone": "+91 90000 11111",
            "contact_email": "student@example.com",
        },
        headers=headers,
    )
    assert claim.status_code == 201, claim.get_json()
    return claim.get_json()["data"]["claim"]


def upload(client, headers, claim_id, doc_type, filename="doc.png", content=None):
    return client.post(
        f"/api/claims/{claim_id}/documents",
        data={
            "doc_type": doc_type,
            "file": (io.BytesIO(content or make_png(doc_type)), filename),
        },
        headers=headers,
        content_type="multipart/form-data",
    )


def test_health_and_public_config(client):
    health = client.get("/api/health")
    assert health.status_code == 200
    assert health.get_json()["data"]["database"]["engine"] == "sqlite"
    config = client.get("/api/config")
    assert config.status_code == 200
    assert config.get_json()["data"]["app_name"] == "ClaimShield AI"


def test_authentication_flow(client):
    headers = register_and_login(client)

    me = client.get("/api/me", headers=headers)
    assert me.status_code == 200
    assert me.get_json()["data"]["user"]["email"] == "student@example.com"

    unauthorised = client.get("/api/claims")
    assert unauthorised.status_code == 401

    duplicate = client.post(
        "/api/register",
        json={
            "full_name": "Test Student",
            "email": "student@example.com",
            "password": "Strong@123",
        },
    )
    assert duplicate.status_code == 409

    bad_login = client.post("/api/login", json={"email": "student@example.com", "password": "wrong"})
    assert bad_login.status_code == 401

    login = client.post(
        "/api/login", json={"email": "student@example.com", "password": "Strong@123"}
    )
    assert login.status_code == 200

    change = client.post(
        "/api/change-password",
        json={"current_password": "Strong@123", "new_password": "NewStrong@456"},
        headers=headers,
    )
    assert change.status_code == 200

    relogin = client.post(
        "/api/login", json={"email": "student@example.com", "password": "NewStrong@456"}
    )
    assert relogin.status_code == 200


def test_forgot_and_reset_password(client):
    register_and_login(client)
    forgot = client.post("/api/forgot-password", json={"email": "student@example.com"})
    assert forgot.status_code == 200
    token = forgot.get_json()["data"].get("reset_token")
    assert token
    reset = client.post(
        "/api/reset-password",
        json={"reset_token": token, "new_password": "ResetPass@9"},
    )
    assert reset.status_code == 200
    login = client.post(
        "/api/login", json={"email": "student@example.com", "password": "ResetPass@9"}
    )
    assert login.status_code == 200


def test_full_claim_ai_pipeline(client):
    headers = register_and_login(client)
    claim = create_policy_and_claim(client, headers)
    claim_id = claim["id"]
    assert claim["status"] == "submitted"

    for doc_type in ["rc", "driving_licence", "insurance_policy", "damage_photo"]:
        response = upload(client, headers, claim_id, doc_type)
        assert response.status_code == 201, response.get_json()
        document = response.get_json()["data"]["documents"][0]
        assert document["verification_status"] in {"verified", "needs_review"}
        if doc_type != "damage_photo":
            assert document["mode"] == "demo"
            assert document["ocr_fields"]

    detail = client.get(f"/api/claims/{claim_id}", headers=headers)
    assert detail.status_code == 200
    data = detail.get_json()["data"]["claim"]
    assert data["status"] == "documents_verification"
    assert len(data["documents"]) == 4

    # Secure file endpoint requires auth and ownership.
    document_id = data["documents"][0]["id"]
    assert client.get(f"/api/documents/{document_id}/file").status_code == 401
    file_response = client.get(f"/api/documents/{document_id}/file", headers=headers)
    assert file_response.status_code == 200

    # OCR re-run endpoint.
    ocr = client.post(f"/api/documents/{document_id}/ocr", headers=headers)
    assert ocr.status_code == 200

    # Damage detection.
    damage = client.post(
        f"/api/claims/{claim_id}/damage-analysis",
        data={"image": (io.BytesIO(make_png("damaged vehicle", noisy=True)), "damage.png")},
        headers=headers,
        content_type="multipart/form-data",
    )
    assert damage.status_code == 201, damage.get_json()
    assessment = damage.get_json()["data"]["assessments"][0]
    assert assessment["mode"] in {"heuristic_demo", "trained_model"}
    assert assessment["category"]
    assert 0 <= assessment["confidence"] <= 1
    assert assessment["image_url"]

    evidence = client.post(f"/api/claims/{claim_id}/evidence-check", headers=headers)
    assert evidence.status_code == 200
    evidence_data = evidence.get_json()["data"]["evidence"]
    assert 0 <= evidence_data["completeness"] <= 100
    assert len(evidence_data["checklist"]) >= 6

    policy = client.post(f"/api/claims/{claim_id}/policy-validation", headers=headers)
    assert policy.status_code == 200
    assert policy.get_json()["data"]["policy"]["status"] == "valid"

    fraud = client.post(f"/api/claims/{claim_id}/fraud-check", headers=headers)
    assert fraud.status_code == 200
    fraud_data = fraud.get_json()["data"]["fraud"]
    assert fraud_data["risk_level"] in {"low", "medium", "high"}
    assert fraud_data["indicators"]
    assert "not proof of fraud" in fraud_data["disclaimer"].lower()

    repair = client.post(f"/api/claims/{claim_id}/repair-estimate", headers=headers)
    assert repair.status_code == 200, repair.get_json()
    repair_data = repair.get_json()["data"]["repair"]
    assert repair_data["total_amount"] > 0
    assert repair_data["line_items"]
    assert "not an insurance" in repair_data["disclaimer"].lower()

    pipeline = client.post(f"/api/claims/{claim_id}/pipeline", headers=headers)
    assert pipeline.status_code == 200, pipeline.get_json()
    assert pipeline.get_json()["data"]["claim"]["status"] == "under_review"

    timeline = client.get(f"/api/claims/{claim_id}/timeline", headers=headers)
    assert timeline.status_code == 200
    stages = timeline.get_json()["data"]["timeline"]
    assert len(stages) == 6
    assert stages[0]["state"] == "completed"
    assert stages[-1]["state"] in {"current", "pending"}

    stats = client.get("/api/dashboard/stats", headers=headers)
    assert stats.status_code == 200
    stats_data = stats.get_json()["data"]["stats"]
    assert stats_data["total_claims"] == 1
    assert stats_data["pending_claims"] == 1
    assert len(stats_data["monthly_claims"]) == 6

    notifications = client.get("/api/notifications", headers=headers)
    assert notifications.status_code == 200
    assert notifications.get_json()["data"]["total"] >= 3

    assistant = client.post(
        "/api/assistant/chat",
        json={"message": "Which documents do I need?", "claim_id": claim_id},
        headers=headers,
    )
    assert assistant.status_code == 200
    reply = assistant.get_json()["data"]
    assert reply["mode"] == "rule_based"
    assert "Registration Certificate" in reply["reply"]

    decision = client.post(
        f"/api/claims/{claim_id}/demo-decision",
        json={"decision": "approved"},
        headers=headers,
    )
    assert decision.status_code == 200
    assert decision.get_json()["data"]["claim"]["status"] == "approved"


def test_expired_policy_is_invalid(client):
    headers = register_and_login(client, email="expired@example.com")
    claim = create_policy_and_claim(client, headers)
    policies = client.get("/api/policies", headers=headers).get_json()["data"]["policies"]
    policy_id = policies[0]["id"]
    updated = client.put(f"/api/policies/{policy_id}", json={"status": "expired"}, headers=headers)
    assert updated.status_code == 200, updated.get_json()

    response = client.post(f"/api/claims/{claim['id']}/policy-validation", headers=headers)
    assert response.status_code == 200, response.get_json()
    result = response.get_json()["data"]["policy"]
    assert result["status"] == "invalid"
    assert result["valid"] is False
    status_check = next(check for check in result["checks"] if check["key"] == "policy_active")
    assert status_check["state"] == "fail"


def test_document_validation_and_ownership(client):
    headers = register_and_login(client)
    claim = create_policy_and_claim(client, headers)
    claim_id = claim["id"]

    invalid_type = upload(
        client, headers, claim_id, "rc", filename="malware.exe", content=b"MZ fake executable"
    )
    assert invalid_type.status_code == 400

    invalid_image = upload(client, headers, claim_id, "rc", filename="fake.png", content=b"not an image")
    assert invalid_image.status_code == 400

    other_headers = register_and_login(client, email="other@example.com")
    forbidden = client.get(f"/api/claims/{claim_id}", headers=other_headers)
    assert forbidden.status_code == 403

    missing_claim = client.post(
        "/api/claims",
        json={
            "policy_number": "POL-1",
            "vehicle_registration": "MH12AB1234",
            "accident_date": date.today().isoformat(),
            "accident_location": "Mumbai",
            "accident_description": "short",
        },
        headers=headers,
    )
    assert missing_claim.status_code == 422


def test_policy_not_found_is_unverified(client):
    headers = register_and_login(client)
    claim = client.post(
        "/api/claims",
        json={
            "policy_number": "POL-UNKNOWN-001",
            "vehicle_registration": "MH12ZZ9999",
            "vehicle_model": "Unknown",
            "vehicle_type": "car",
            "accident_date": (date.today() - timedelta(days=1)).isoformat(),
            "accident_time": "12:00",
            "accident_location": "Pune",
            "accident_description": "A detailed description of a minor collision with no stored policy.",
            "accident_type": "collision",
            "contact_email": "student@example.com",
        },
        headers=headers,
    )
    assert claim.status_code == 201, claim.get_json()
    claim_id = claim.get_json()["data"]["claim"]["id"]
    policy = client.post(f"/api/claims/{claim_id}/policy-validation", headers=headers)
    assert policy.status_code == 200
    assert policy.get_json()["data"]["policy"]["status"] == "unverified"
    assert policy.get_json()["data"]["policy"]["valid"] is False
