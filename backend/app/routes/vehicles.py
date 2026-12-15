"""Vehicle and insurance policy management routes."""
from __future__ import annotations

from flask import g

from ..extensions import db
from ..models import InsurancePolicy, Vehicle
from ..utils.responses import ApiError, created, ok
from ..utils.security import auth_required
from ..utils.time_utils import normalize_registration, parse_date
from ..utils.validators import sanitize
from ..utils.validators import validate_policy_number, validate_registration
from .helpers import commit, json_body


def _user_vehicle(user, vehicle_id) -> Vehicle:
    vehicle = db.session.get(Vehicle, vehicle_id)
    if not vehicle or vehicle.user_id != user.id:
        raise ApiError("Vehicle not found.", 404, "vehicle_not_found")
    return vehicle


def register_routes(bp):
    @bp.get("/vehicles")
    @auth_required
    def list_vehicles():
        vehicles = Vehicle.query.filter_by(user_id=g.current_user.id).order_by(Vehicle.created_at.desc()).all()
        return ok({"vehicles": [v.to_dict() for v in vehicles]})

    @bp.post("/vehicles")
    @auth_required
    def add_vehicle():
        payload = json_body()
        registration = normalize_registration(payload.get("registration_number", ""))
        if not validate_registration(registration):
            raise ApiError("Enter a valid vehicle registration number.", 422, "validation_error")
        if Vehicle.query.filter_by(user_id=g.current_user.id, registration_number=registration).first():
            raise ApiError("This vehicle is already in your garage.", 409, "vehicle_exists")
        year = payload.get("manufacture_year")
        try:
            year = int(year) if year not in (None, "") else None
        except (TypeError, ValueError):
            raise ApiError("Manufacture year must be a number.", 422, "validation_error")
        if year and (year < 1950 or year > 2100):
            raise ApiError("Enter a valid manufacture year.", 422, "validation_error")
        vehicle = Vehicle(
            user_id=g.current_user.id,
            registration_number=registration,
            make=sanitize(payload.get("make"), 80),
            model=sanitize(payload.get("model"), 80),
            vehicle_type=(sanitize(payload.get("vehicle_type"), 40) or "car").lower(),
            manufacture_year=year,
            color=sanitize(payload.get("color"), 40),
        )
        db.session.add(vehicle)
        commit()
        return created({"vehicle": vehicle.to_dict()}, "Vehicle added.")

    @bp.put("/vehicles/<int:vehicle_id>")
    @auth_required
    def update_vehicle(vehicle_id):
        vehicle = _user_vehicle(g.current_user, vehicle_id)
        payload = json_body()
        if "registration_number" in payload:
            registration = normalize_registration(payload.get("registration_number", ""))
            if not validate_registration(registration):
                raise ApiError("Enter a valid vehicle registration number.", 422, "validation_error")
            duplicate = Vehicle.query.filter(
                Vehicle.user_id == g.current_user.id,
                Vehicle.registration_number == registration,
                Vehicle.id != vehicle.id,
            ).first()
            if duplicate:
                raise ApiError("Another vehicle already uses this registration.", 409, "vehicle_exists")
            vehicle.registration_number = registration
        for field, limit in [("make", 80), ("model", 80), ("color", 40)]:
            if field in payload:
                setattr(vehicle, field, sanitize(payload.get(field), limit))
        if "vehicle_type" in payload:
            vehicle.vehicle_type = (sanitize(payload.get("vehicle_type"), 40) or "car").lower()
        if "manufacture_year" in payload:
            try:
                vehicle.manufacture_year = int(payload.get("manufacture_year")) if payload.get("manufacture_year") else None
            except (TypeError, ValueError):
                raise ApiError("Manufacture year must be a number.", 422, "validation_error")
        commit()
        return ok({"vehicle": vehicle.to_dict()}, "Vehicle updated.")

    @bp.delete("/vehicles/<int:vehicle_id>")
    @auth_required
    def delete_vehicle(vehicle_id):
        vehicle = _user_vehicle(g.current_user, vehicle_id)
        if vehicle.claims:
            raise ApiError("This vehicle has claims and cannot be deleted.", 409, "vehicle_in_use")
        db.session.delete(vehicle)
        commit()
        return ok(message="Vehicle removed.")

    # ------------------------------------------------------------------ policies
    @bp.get("/policies")
    @auth_required
    def list_policies():
        policies = (
            InsurancePolicy.query.filter_by(user_id=g.current_user.id)
            .order_by(InsurancePolicy.end_date.desc())
            .all()
        )
        return ok({"policies": [p.to_dict() for p in policies]})

    @bp.post("/policies")
    @auth_required
    def add_policy():
        payload = json_body()
        policy_number = sanitize(payload.get("policy_number"), 80).upper()
        if not validate_policy_number(policy_number):
            raise ApiError("Enter a valid policy number.", 422, "validation_error")
        if InsurancePolicy.query.filter_by(policy_number=policy_number).first():
            raise ApiError("A policy with this number already exists.", 409, "policy_exists")
        start = parse_date(payload.get("start_date"))
        end = parse_date(payload.get("end_date"))
        if not start or not end:
            raise ApiError("Valid policy start and end dates are required.", 422, "validation_error")
        if end <= start:
            raise ApiError("Policy end date must be after the start date.", 422, "validation_error")
        vehicle_id = payload.get("vehicle_id")
        if vehicle_id:
            _user_vehicle(g.current_user, int(vehicle_id))
        coverage = payload.get("coverage_amount")
        try:
            coverage = float(coverage) if coverage not in (None, "") else None
        except (TypeError, ValueError):
            raise ApiError("Coverage amount must be a number.", 422, "validation_error")
        policy = InsurancePolicy(
            user_id=g.current_user.id,
            vehicle_id=vehicle_id,
            policy_number=policy_number,
            insurer_name=sanitize(payload.get("insurer_name"), 120),
            policy_type=sanitize(payload.get("policy_type"), 60) or "comprehensive",
            start_date=start,
            end_date=end,
            coverage_amount=coverage,
            deductible=0,
            status=(sanitize(payload.get("status"), 30) or "active").lower(),
            coverage_details=payload.get("coverage_details") if isinstance(payload.get("coverage_details"), dict) else {},
        )
        db.session.add(policy)
        commit()
        return created({"policy": policy.to_dict()}, "Policy added.")

    @bp.put("/policies/<int:policy_id>")
    @auth_required
    def update_policy(policy_id):
        policy = db.session.get(InsurancePolicy, policy_id)
        if not policy or policy.user_id != g.current_user.id:
            raise ApiError("Policy not found.", 404, "policy_not_found")
        payload = json_body()
        if "insurer_name" in payload:
            policy.insurer_name = sanitize(payload.get("insurer_name"), 120)
        if "policy_type" in payload:
            policy.policy_type = sanitize(payload.get("policy_type"), 60) or policy.policy_type
        if "start_date" in payload:
            start = parse_date(payload.get("start_date"))
            if not start:
                raise ApiError("Invalid start date.", 422, "validation_error")
            policy.start_date = start
        if "end_date" in payload:
            end = parse_date(payload.get("end_date"))
            if not end:
                raise ApiError("Invalid end date.", 422, "validation_error")
            policy.end_date = end
        if policy.start_date and policy.end_date and policy.end_date <= policy.start_date:
            raise ApiError("Policy end date must be after the start date.", 422, "validation_error")
        if "coverage_amount" in payload:
            try:
                policy.coverage_amount = float(payload.get("coverage_amount")) if payload.get("coverage_amount") else None
            except (TypeError, ValueError):
                raise ApiError("Coverage amount must be a number.", 422, "validation_error")
        if "status" in payload:
            policy.status = (sanitize(payload.get("status"), 30) or "active").lower()
        if "vehicle_id" in payload and payload.get("vehicle_id"):
            _user_vehicle(g.current_user, int(payload.get("vehicle_id")))
            policy.vehicle_id = int(payload.get("vehicle_id"))
        commit()
        return ok({"policy": policy.to_dict()}, "Policy updated.")

    @bp.delete("/policies/<int:policy_id>")
    @auth_required
    def delete_policy(policy_id):
        policy = db.session.get(InsurancePolicy, policy_id)
        if not policy or policy.user_id != g.current_user.id:
            raise ApiError("Policy not found.", 404, "policy_not_found")
        if policy.claims:
            raise ApiError("This policy is linked to existing claims.", 409, "policy_in_use")
        db.session.delete(policy)
        commit()
        return ok(message="Policy removed.")
