"""Vehicle damage detection.

Priority 1: a trained Keras model at ml_models/damage_detection/damage_model.keras.
Priority 2: an explainable OpenCV heuristic (clearly labelled demo mode).
Priority 3: a Pillow heuristic when OpenCV is missing.

The heuristic never claims trained-model accuracy. Every response carries
`mode`, `engine` and `notes` so the UI can show the limitation.
"""
from __future__ import annotations

import json
import math
import threading
from pathlib import Path

import numpy as np
from flask import current_app

from ..utils.constants import DAMAGE_CATEGORIES

_MODEL_LOCK = threading.Lock()
_MODEL_CACHE = {"loaded": False, "model": None, "labels": [], "error": None}


def _softmax(values: list[float], temperature: float = 1.0) -> list[float]:
    scaled = [value / max(temperature, 1e-6) for value in values]
    peak = max(scaled) if scaled else 0
    exps = [math.exp(value - peak) for value in scaled]
    total = sum(exps) or 1
    return [value / total for value in exps]


def _load_trained_model():
    with _MODEL_LOCK:
        if _MODEL_CACHE["loaded"]:
            return _MODEL_CACHE
        _MODEL_CACHE["loaded"] = True
        model_path = Path(current_app.config["DAMAGE_MODEL_PATH"])
        labels_path = Path(current_app.config["DAMAGE_LABELS_PATH"])
        if not model_path.exists():
            _MODEL_CACHE["error"] = "No trained damage model file found."
            return _MODEL_CACHE
        try:
            import tensorflow as tf  # noqa: F401

            _MODEL_CACHE["model"] = tf.keras.models.load_model(model_path)
            if labels_path.exists():
                data = json.loads(labels_path.read_text(encoding="utf-8"))
                _MODEL_CACHE["labels"] = data.get("labels", DAMAGE_CATEGORIES)
            else:
                _MODEL_CACHE["labels"] = DAMAGE_CATEGORIES
        except Exception as exc:  # pragma: no cover - optional dependency
            _MODEL_CACHE["error"] = f"Trained model could not be loaded: {exc}"
        return _MODEL_CACHE


def _model_available() -> bool:
    return _load_trained_model()["model"] is not None


def _predict_with_model(path: str) -> dict:
    import cv2

    cache = _load_trained_model()
    model = cache["model"]
    labels = cache["labels"] or DAMAGE_CATEGORIES
    image = cv2.imread(path)
    image = cv2.cvtColor(image, cv2.COLOR_BGR2RGB)
    image = cv2.resize(image, (224, 224))
    batch = np.expand_dims(image.astype("float32") / 255.0, axis=0)
    prediction = model.predict(batch, verbose=0)[0]
    scores = {label: float(score) for label, score in zip(labels, prediction)}
    category = max(scores, key=scores.get)
    confidence = float(scores[category])
    severity = "severe" if confidence > 0.8 else "moderate" if confidence > 0.55 else "minor"
    return {
        "category": category,
        "confidence": round(confidence, 4),
        "severity": severity,
        "location": _estimate_location(path),
        "scores": {k: round(v, 4) for k, v in scores.items()},
        "engine": "keras_damage_model",
        "mode": "trained_model",
        "notes": "Prediction produced by the trained Keras model.",
        "model_available": True,
    }


def _estimate_location(path: str) -> str | None:
    try:
        import cv2

        image = cv2.imread(path)
        if image is None:
            return None
        image = cv2.resize(image, (480, 320))
        gray = cv2.cvtColor(image, cv2.COLOR_BGR2GRAY)
        edges = cv2.Canny(gray, 80, 180)
        height, width = edges.shape
        rows, cols = 3, 3
        best = (0, 0, 0)
        for row in range(rows):
            for col in range(cols):
                cell = edges[row * height // rows:(row + 1) * height // rows,
                             col * width // cols:(col + 1) * width // cols]
                density = float(cell.mean())
                if density > best[2]:
                    best = (row, col, density)
        vertical = ["upper", "middle", "lower"][best[0]]
        horizontal = ["left", "centre", "right"][best[1]]
        return f"{vertical} {horizontal} region"
    except Exception:
        return None


def _heuristic_opencv(path: str) -> dict:
    import cv2

    image = cv2.imread(path)
    if image is None:
        raise ValueError("Image could not be decoded.")

    max_dim = 900
    height, width = image.shape[:2]
    if max(height, width) > max_dim:
        scale = max_dim / max(height, width)
        image = cv2.resize(image, None, fx=scale, fy=scale, interpolation=cv2.INTER_AREA)

    gray = cv2.cvtColor(image, cv2.COLOR_BGR2GRAY)
    hsv = cv2.cvtColor(image, cv2.COLOR_BGR2HSV)
    blurred = cv2.GaussianBlur(gray, (5, 5), 0)
    laplacian = cv2.Laplacian(blurred, cv2.CV_64F)
    lap_var = float(laplacian.var())
    gradient_x = cv2.Sobel(blurred, cv2.CV_64F, 1, 0, ksize=3)
    gradient_y = cv2.Sobel(blurred, cv2.CV_64F, 0, 1, ksize=3)
    gradient_mag = np.sqrt(gradient_x ** 2 + gradient_y ** 2)
    gradient_mean = float(gradient_mag.mean())
    edges = cv2.Canny(blurred, 70, 160)
    edge_density = float(edges.mean() / 255.0)

    brightness = gray.astype("float32") / 255.0
    dark_ratio = float((brightness < 0.18).mean())
    bright_ratio = float((brightness > 0.88).mean())
    saturation = float(hsv[:, :, 1].mean() / 255.0)

    height, width = gray.shape
    bottom_edges = float(edges[int(height * 0.62):, :].mean() / 255.0)
    top_edges = float(edges[: int(height * 0.38), :].mean() / 255.0)

    # Normalise image statistics into interpretable 0..1 signals.
    edge_signal = min(1.0, edge_density / 0.16)
    contrast_signal = min(1.0, gradient_mean / 55.0)
    texture_signal = min(1.0, math.log1p(lap_var) / 9.0)
    glass_signal = min(1.0, bright_ratio / 0.11 + edge_density / 0.25 * 0.4)
    bumper_signal = min(1.0, bottom_edges / 0.16)
    dark_signal = min(1.0, dark_ratio / 0.22)

    raw_scores = {
        "scratch": 0.9 * edge_signal + 0.7 * contrast_signal + 0.2 * saturation,
        "dent": 0.8 * texture_signal + 0.6 * contrast_signal + 0.3 * dark_signal,
        "broken_glass": 0.9 * glass_signal + 0.5 * edge_signal + 0.2 * top_edges / 0.16,
        "bumper_damage": 0.9 * bumper_signal + 0.4 * dark_signal + 0.2 * edge_signal,
        "other_damage": 0.4 * (edge_signal + texture_signal + dark_signal),
    }
    probabilities = _softmax(list(raw_scores.values()), temperature=0.45)
    scores = {category: round(prob, 4) for category, prob in zip(DAMAGE_CATEGORIES, probabilities)}
    ranked = sorted(scores.items(), key=lambda item: item[1], reverse=True)
    category, probability = ranked[0]

    strength = min(1.0, 0.45 * edge_signal + 0.3 * texture_signal + 0.15 * dark_signal + 0.1 * glass_signal)
    if strength < 0.28:
        category = "no_visible_damage"
        confidence = round(min(0.55, 0.5 + (0.28 - strength)), 4)
        severity = "none"
        notes = (
            "The heuristic found weak damage signals. This is not a validated assessment; "
            "a full-resolution, well-lit photograph and a trained model are required for reliable detection."
        )
    else:
        confidence = round(min(0.62, max(0.3, probability)), 4)
        severity = "severe" if strength > 0.72 else "moderate" if strength > 0.5 else "minor"
        notes = (
            "Development/demo mode: OpenCV image statistics produced this preliminary estimate. "
            "No trained damage classifier is installed, so confidence is capped. "
            "Add ml_models/damage_detection/damage_model.keras for trained predictions."
        )

    return {
        "category": category,
        "confidence": confidence,
        "severity": severity,
        "location": _estimate_location(path),
        "scores": scores,
        "engine": "opencv_heuristic",
        "mode": "heuristic_demo",
        "notes": notes,
        "model_available": False,
        "signals": {
            "edge_density": round(edge_density, 4),
            "texture": round(texture_signal, 4),
            "contrast": round(contrast_signal, 4),
            "dark_ratio": round(dark_ratio, 4),
            "bright_ratio": round(bright_ratio, 4),
            "damage_strength": round(strength, 4),
        },
    }


def _heuristic_pillow(path: str) -> dict:
    from PIL import Image, ImageFilter, ImageStat

    image = Image.open(path).convert("RGB").resize((512, 384))
    gray = image.convert("L")
    edges = gray.filter(ImageFilter.FIND_EDGES)
    stats = ImageStat.Stat(gray)
    edge_stats = ImageStat.Stat(edges)
    brightness = stats.mean[0] / 255.0
    edge_mean = edge_stats.mean[0] / 255.0
    edge_std = edge_stats.stddev[0] / 255.0
    contrast = min(1.0, edge_mean * 6)
    texture = min(1.0, edge_std * 4)
    glass = min(1.0, 1 - abs(brightness - 0.72) * 2)
    raw = {
        "scratch": 0.7 * contrast + 0.5 * texture,
        "dent": 0.8 * texture + 0.3 * (1 - brightness),
        "broken_glass": 0.6 * glass + 0.5 * contrast,
        "bumper_damage": 0.5 * texture + 0.3 * contrast,
        "other_damage": 0.3 * (contrast + texture),
    }
    probabilities = _softmax(list(raw.values()), temperature=0.5)
    scores = {category: round(p, 4) for category, p in zip(DAMAGE_CATEGORIES, probabilities)}
    category = max(scores, key=scores.get)
    strength = min(1.0, 0.5 * contrast + 0.5 * texture)
    if strength < 0.28:
        category = "no_visible_damage"
        severity = "none"
    else:
        severity = "severe" if strength > 0.72 else "moderate" if strength > 0.5 else "minor"
    return {
        "category": category,
        "confidence": round(min(0.5, max(0.3, scores.get(category, 0.3))), 4),
        "severity": severity,
        "location": None,
        "scores": scores,
        "engine": "pillow_heuristic",
        "mode": "heuristic_demo",
        "notes": (
            "Development/demo mode: OpenCV is unavailable, so this coarse Pillow image-statistics "
            "estimate was used. Install opencv-python-headless and a trained model for better results."
        ),
        "model_available": False,
        "signals": {
            "brightness": round(brightness, 4),
            "edge_contrast": round(contrast, 4),
            "texture": round(texture, 4),
            "damage_strength": round(strength, 4),
        },
    }


def analyse_image(path: str) -> dict:
    if _model_available():
        try:
            return _predict_with_model(path)
        except Exception as exc:  # fall back but stay transparent
            fallback_reason = f"Trained model inference failed: {exc}"
        else:
            fallback_reason = ""
    else:
        fallback_reason = _load_trained_model()["error"] or "No trained model installed."

    try:
        result = _heuristic_opencv(path)
    except Exception:
        result = _heuristic_pillow(path)
    if fallback_reason:
        result["notes"] = f"{result['notes']} ({fallback_reason})"
    return result
