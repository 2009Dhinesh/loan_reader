"""Train a vehicle-damage image classifier for ClaimShield AI.

The backend (`app/services/damage_service.py`) expects:
  * a Keras model saved as ``damage_model.keras`` that accepts a
    224x224x3 float image in the 0..1 range, and
  * ``labels.json`` describing the output-class order.

This script uses MobileNetV2 transfer learning, which trains quickly on a modest
CPU/GPU. It writes both files into the output directory.

Usage
-----
    python train_damage_model.py --data-dir C:/datasets/car-damage --epochs 15

Dataset layout (one sub-folder per class):
    dataset/
        scratch/
        dent/
        broken_glass/
        bumper_damage/
        other_damage/

Requires TensorFlow (Python 3.11/3.12 recommended):
    python -m pip install tensorflow
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

# Canonical classes used across the API. The dataset may use a subset, but the
# saved labels.json is generated from the actual folders so the model's output
# order always matches what the backend reads.
DEFAULT_CLASSES = ["scratch", "dent", "broken_glass", "bumper_damage", "other_damage"]


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Train the ClaimShield damage classifier.")
    parser.add_argument("--data-dir", required=True, help="Folder containing one sub-folder per class.")
    parser.add_argument("--epochs", type=int, default=15)
    parser.add_argument("--batch-size", type=int, default=32)
    parser.add_argument("--image-size", type=int, default=224)
    parser.add_argument("--validation-split", type=float, default=0.2)
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument(
        "--output-dir",
        default=str(Path(__file__).resolve().parent),
        help="Where to write damage_model.keras and labels.json.",
    )
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    data_dir = Path(args.data_dir)
    output_dir = Path(args.output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)

    if not data_dir.exists():
        raise SystemExit(f"Dataset folder not found: {data_dir}")

    import tensorflow as tf

    print(f"TensorFlow {tf.__version__}")
    image_size = (args.image_size, args.image_size)

    train_ds = tf.keras.utils.image_dataset_from_directory(
        data_dir,
        validation_split=args.validation_split,
        subset="training",
        seed=args.seed,
        image_size=image_size,
        batch_size=args.batch_size,
    )
    val_ds = tf.keras.utils.image_dataset_from_directory(
        data_dir,
        validation_split=args.validation_split,
        subset="validation",
        seed=args.seed,
        image_size=image_size,
        batch_size=args.batch_size,
    )

    class_names = list(train_ds.class_names)
    if not class_names:
        raise SystemExit("No class folders found in the dataset directory.")
    print(f"Classes ({len(class_names)}): {class_names}")

    # Normalise to 0..1 inside the model so the backend can feed raw pixels.
    normalisation = tf.keras.layers.Rescaling(1.0 / 255.0)

    data_augmentation = tf.keras.Sequential(
        [
            tf.keras.layers.RandomFlip("horizontal"),
            tf.keras.layers.RandomRotation(0.06),
            tf.keras.layers.RandomZoom(0.1),
            tf.keras.layers.RandomContrast(0.1),
        ],
        name="augmentation",
    )

    base = tf.keras.applications.MobileNetV2(
        input_shape=(args.image_size, args.image_size, 3),
        include_top=False,
        weights="imagenet",
    )
    base.trainable = False

    inputs = tf.keras.Input(shape=(args.image_size, args.image_size, 3), name="image")
    x = data_augmentation(inputs)
    x = normalisation(x)
    x = base(x, training=False)
    x = tf.keras.layers.GlobalAveragePooling2D()(x)
    x = tf.keras.layers.Dropout(0.25)(x)
    outputs = tf.keras.layers.Dense(len(class_names), activation="softmax", name="damage")(x)
    model = tf.keras.Model(inputs, outputs, name="claimshield_damage")

    model.compile(
        optimizer=tf.keras.optimizers.Adam(learning_rate=1e-3),
        loss="sparse_categorical_crossentropy",
        metrics=["accuracy"],
    )
    model.summary()

    callbacks = [
        tf.keras.callbacks.EarlyStopping(patience=4, restore_best_weights=True),
        tf.keras.callbacks.ReduceLROnPlateau(patience=2, factor=0.5),
    ]

    model.fit(train_ds, validation_data=val_ds, epochs=args.epochs, callbacks=callbacks)

    # Optional fine-tuning of the top feature block for a few epochs.
    base.trainable = True
    for layer in base.layers[:-30]:
        layer.trainable = False
    model.compile(
        optimizer=tf.keras.optimizers.Adam(learning_rate=1e-5),
        loss="sparse_categorical_crossentropy",
        metrics=["accuracy"],
    )
    model.fit(
        train_ds,
        validation_data=val_ds,
        epochs=max(3, args.epochs // 3),
        callbacks=[tf.keras.callbacks.EarlyStopping(patience=3, restore_best_weights=True)],
    )

    model_path = output_dir / "damage_model.keras"
    labels_path = output_dir / "labels.json"
    model.save(model_path)
    labels_path.write_text(
        json.dumps({"labels": class_names, "image_size": args.image_size}, indent=2),
        encoding="utf-8",
    )

    print("\nSaved:")
    print(f"  model : {model_path}")
    print(f"  labels: {labels_path}")
    print("Restart the Flask API so it picks up the new model.")


if __name__ == "__main__":
    main()
