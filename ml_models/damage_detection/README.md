# Damage Detection Model

A TensorFlow/Keras image classifier for five vehicle-damage categories:
`scratch`, `dent`, `broken_glass`, `bumper_damage`, `other_damage`.

## Train

```bash
python -m pip install tensorflow      # Python 3.11/3.12
python train_damage_model.py --data-dir "C:/datasets/car-damage" --epochs 15
```

Dataset layout:

```
car-damage/
├── scratch/
├── dent/
├── broken_glass/
├── bumper_damage/
└── other_damage/
```

The script uses MobileNetV2 transfer learning with light augmentation,
normalises pixels to `0..1` inside the model, and fine-tunes the top block.

## Outputs

* `damage_model.keras` — loaded by `backend/app/services/damage_service.py`
* `labels.json` — `{ "labels": [...], "image_size": 224 }`

## Backend integration

Defaults in `backend/app/config.py`:

```python
DAMAGE_MODEL_PATH  = ".../ml_models/damage_detection/damage_model.keras"
DAMAGE_LABELS_PATH = ".../ml_models/damage_detection/labels.json"
```

Override with `DAMAGE_MODEL_PATH` / `DAMAGE_LABELS_PATH` in `backend/.env`.

When the model is present **and** TensorFlow is importable, `GET /api/ai/status`
reports `mode: "trained_model"` and the app stops showing the heuristic badge.

## Fallback

If the model or TensorFlow is unavailable, the service uses an explainable
OpenCV/Pillow heuristic labelled `heuristic_demo`. That fallback is intentionally
conservative and must not be presented as a validated model.

## Dataset & ethics

Use a dataset you are licensed to use (for example an open car-damage dataset or
your own photographs). Record the licence, class balance and any bias
considerations in your report. Model output is decision support for a human
surveyor, never an automatic settlement.
