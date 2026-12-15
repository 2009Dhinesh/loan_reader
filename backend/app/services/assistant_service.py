"""In-app AI assistant - transparent rule-based assistant.

No external LLM is called. Every response is generated locally from intent
rules and, optionally, the user's real claim data. The UI labels this as a
rule-based assistant.
"""
from __future__ import annotations

import re

from ..models import Claim
from ..utils.constants import DOCUMENT_TYPES

INTENTS = [
    {
        "name": "new_claim",
        "keywords": ["new claim", "submit", "file a claim", "start claim", "register claim", "how to claim"],
        "suggestions": ["Which documents are required?", "How does verification work?", "Track my claim"],
    },
    {
        "name": "documents",
        "keywords": ["document", "rc", "licence", "license", "policy", "required", "upload"],
        "suggestions": ["How do I upload images?", "How does OCR work?", "What is evidence gap detection?"],
    },
    {
        "name": "damage",
        "keywords": ["damage", "photo", "picture", "image", "camera", "dent", "scratch", "glass", "bumper"],
        "suggestions": ["How accurate is damage detection?", "Estimate repair cost", "Track my claim"],
    },
    {
        "name": "verification",
        "keywords": ["ocr", "verify", "verification", "extract", "read", "tesseract"],
        "suggestions": ["What if my document is unreadable?", "Which documents are required?", "Track my claim"],
    },
    {
        "name": "evidence",
        "keywords": ["evidence", "missing", "gap", "incomplete", "checklist", "completeness"],
        "suggestions": ["Which documents are required?", "How do I improve my evidence score?", "Track my claim"],
    },
    {
        "name": "fraud",
        "keywords": ["fraud", "risk", "suspicious", "duplicate", "flagged"],
        "suggestions": ["Is a high risk score a rejection?", "How is risk calculated?", "Track my claim"],
    },
    {
        "name": "policy",
        "keywords": ["coverage", "policy valid", "expired", "validity", "cover", "claim rejected"],
        "suggestions": ["What if the policy is not found?", "Track my claim", "Estimate repair cost"],
    },
    {
        "name": "repair",
        "keywords": ["repair", "cost", "estimate", "amount", "money", "settlement", "pay"],
        "suggestions": ["How is the estimate calculated?", "Is this the final settlement?", "Start a new claim"],
    },
    {
        "name": "tracking",
        "keywords": ["track", "status", "progress", "timeline", "stage", "decision", "approved", "rejected"],
        "suggestions": ["What are the claim stages?", "Why is my claim under review?", "Show missing documents"],
    },
    {
        "name": "notifications",
        "keywords": ["notification", "alert", "message", "update"],
        "suggestions": ["Track my claim", "How do I change notification settings?", "Contact support"],
    },
    {
        "name": "account",
        "keywords": ["password", "login", "account", "profile", "email", "forgot"],
        "suggestions": ["How do I reset my password?", "Contact support", "What is this app?"],
    },
    {
        "name": "support",
        "keywords": ["support", "help", "contact", "human", "officer", "phone"],
        "suggestions": ["Track my claim", "What are the claim stages?", "How does AI work?"],
    },
    {
        "name": "about",
        "keywords": ["about", "app", "project", "ai work", "how does ai", "technology"],
        "suggestions": ["How accurate is damage detection?", "How is risk calculated?", "Which documents are required?"],
    },
]

DOC_LIST = (
    "For a motor claim you need:\n"
    "1. Vehicle Registration Certificate (RC)\n"
    "2. Valid Driving Licence\n"
    "3. Insurance Policy document\n"
    "4. Clear photographs of the damaged vehicle (2+ angles)\n"
    "5. Optional: FIR/police report, repair invoice, witness statement"
)


def _match_intent(message: str) -> str:
    text = message.lower()
    best = ("general", 0)
    for intent in INTENTS:
        score = 0
        for keyword in intent["keywords"]:
            if keyword in text:
                score += len(keyword.split())
        if score > best[1]:
            best = (intent["name"], score)
    return best[0]


def _suggestions_for(intent_name: str, claim: Claim | None) -> list[str]:
    for intent in INTENTS:
        if intent["name"] == intent_name:
            suggestions = list(intent["suggestions"])
            break
    else:
        suggestions = ["How do I submit a claim?", "Which documents are required?", "Track my claim"]
    if claim:
        suggestions.insert(0, f"Status of {claim.claim_reference}")
    return suggestions[:4]


def _claim_context(claim: Claim | None) -> str:
    if not claim:
        return ""
    evidence = claim.latest_evidence
    text = (
        f"\n\nYour claim {claim.claim_reference} is currently at the "
        f"'{claim.status.replace('_', ' ').title()}' stage ({claim.progress_percent}% complete)."
    )
    if evidence:
        text += f" Evidence completeness is {evidence.completeness:.0f}%."
        if evidence.missing:
            text += " Pending: " + ", ".join(evidence.missing[:3]) + "."
    if claim.risk_level:
        text += f" Current risk flag: {claim.risk_level} (human review only, not a fraud finding)."
    return text


def generate_reply(message: str, claim: Claim | None = None) -> dict:
    intent = _match_intent(message)
    context = _claim_context(claim)

    if intent == "new_claim":
        reply = (
            "To submit a new motor claim:\n"
            "1. Tap the + button in the bottom navigation.\n"
            "2. Enter your policy number, vehicle details and accident details.\n"
            "3. Upload your RC, driving licence, insurance policy and damage photographs.\n"
            "4. Run the AI checks (document OCR, damage detection, evidence and policy validation).\n"
            "5. Track progress from My Claims."
            + context
        )
    elif intent == "documents":
        reply = DOC_LIST + "\n\nUse Document Verification to upload each one. Documents are validated by type and size, and OCR extracts key fields." + context
    elif intent == "damage":
        reply = (
            "Open AI Damage Detection, choose the claim, then capture or upload clear, well-lit photos. "
            "The system analyses each image and classifies scratch, dent, broken glass, bumper damage or other visible damage, with a confidence score.\n\n"
            "Transparency note: unless a trained Keras model is installed, the app runs in clearly-labelled heuristic demo mode. "
            "Heuristic results are preliminary and must not be treated as an accurate assessment." + context
        )
    elif intent == "verification":
        reply = (
            "Document verification uses Tesseract OCR with OpenCV pre-processing. It extracts fields such as registration number, policy number, licence number and validity dates, then checks required fields. "
            "If Tesseract is unavailable the app shows a clearly labelled DEMO banner instead of pretending OCR succeeded."
            + context
        )
    elif intent == "evidence":
        reply = (
            "The Evidence Gap Detector scores six groups: mandatory documents, damage photos, accident information, OCR verification, policy validation and AI assessment. "
            "It shows a completeness percentage, a checklist, missing items and concrete next actions." + context
        )
    elif intent == "fraud":
        reply = (
            "The fraud module combines explainable rules with an IsolationForest baseline. It looks for duplicate descriptions, repeated claims, late reporting, high estimate-to-coverage ratios, missing evidence and policy issues.\n\n"
            "A high score only flags the claim for human review. It is not proof of fraud and never automatically rejects a customer." + context
        )
    elif intent == "policy":
        reply = (
            "Policy validation checks that the policy exists, belongs to you, covers the vehicle, is active, and that the accident date falls inside the policy period. "
            "If any detail is missing, the result is 'unverified' rather than assuming coverage. You can run it from Policy Validation." + context
        )
    elif intent == "repair":
        reply = (
            "The repair estimate uses detected damage categories, severity and a configured workshop cost table, then adds labour and tax. "
            "It is an indicative amount only - not an approved insurance settlement. Run AI Damage Detection first, then open Repair Cost Estimation." + context
        )
    elif intent == "tracking":
        reply = (
            "Claim stages: 1) Claim Submitted, 2) Document Verification, 3) AI Damage Assessment, 4) Evidence Verification, 5) Claim Under Review, 6) Final Decision.\n"
            "Open My Claims and tap a claim to see its live timeline, AI results and pending actions." + context
        )
    elif intent == "notifications":
        reply = (
            "You receive notifications for submission, missing documents, AI completion, review start and final decisions. "
            "Open Notifications from the dashboard bell or the side drawer; preferences are in Settings." + context
        )
    elif intent == "account":
        reply = (
            "You can edit your profile, manage vehicles, change your password and update notification or theme preferences in Profile and Settings. "
            "If you forgot your password, use 'Forgot password' on the login screen to receive a development reset token."
            + context
        )
    elif intent == "support":
        reply = (
            "For help, open Help & Support. You can reach the claims team at support@claimshield.ai or +91 1800 000 000. "
            "For urgent accidents, contact your insurer's 24x7 helpline first." + context
        )
    elif intent == "about":
        reply = (
            "ClaimShield AI is an academic motor-insurance claim automation prototype. Flutter frontend, Flask REST API, MySQL database, Tesseract OCR, OpenCV image processing, scikit-learn risk scoring and an optional Keras damage model. "
            "All AI results are decision-support only and are reviewed by a human claims officer." + context
        )
    else:
        reply = (
            "I can help with submitting a claim, required documents, OCR verification, damage detection, evidence gaps, fraud risk, policy coverage, repair estimates and tracking.\n\n"
            "Try asking: 'Which documents do I need?' or 'How do I track my claim?'" + context
        )

    return {
        "reply": reply,
        "intent": intent,
        "suggestions": _suggestions_for(intent, claim),
        "mode": "rule_based",
        "disclaimer": "Rule-based assistant (no external AI service). For claim decisions, contact a human claims officer.",
    }
