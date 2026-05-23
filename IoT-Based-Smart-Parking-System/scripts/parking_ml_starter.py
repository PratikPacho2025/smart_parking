"""
Prototype ML pipeline for Smart Parking occupancy prediction.

Expected input columns:
- created_at: timestamp
- field2: occupancy indicator (0 = free, 1 = occupied)

Usage:
    python scripts/parking_ml_starter.py --data data/parking_raw.csv
"""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
from pathlib import Path

import numpy as np
import pandas as pd
from sklearn.linear_model import LinearRegression
from sklearn.metrics import mean_absolute_error, mean_squared_error


REQUIRED_COLUMNS = ["created_at", "field2"]


def load_dataset(csv_path: Path) -> pd.DataFrame:
    """Load dataset from a CSV file."""
    if not csv_path.exists():
        raise FileNotFoundError(f"Dataset not found: {csv_path}")

    df = pd.read_csv(csv_path)
    missing = [col for col in REQUIRED_COLUMNS if col not in df.columns]
    if missing:
        raise ValueError(
            "Missing required columns: "
            + ", ".join(missing)
            + f". Found columns: {list(df.columns)}"
        )
    return df


def clean_data(df: pd.DataFrame) -> pd.DataFrame:
    """Keep required columns and remove invalid rows."""
    # Keep only required fields for this prototype.
    df = df[REQUIRED_COLUMNS].copy()

    # Parse timestamp and occupancy values.
    df["created_at"] = pd.to_datetime(df["created_at"], errors="coerce", utc=True)
    df["occupied"] = pd.to_numeric(df["field2"], errors="coerce")

    # Drop rows with invalid timestamp or occupancy.
    df = df.dropna(subset=["created_at", "occupied"]).copy()

    # Keep only valid occupancy values in {0, 1}.
    df = df[df["occupied"].isin([0, 1])].copy()

    # Remove duplicates if same event appears multiple times.
    df = df.drop_duplicates(subset=["created_at", "occupied"]).copy()

    # Sort by time for time-based split.
    df = df.sort_values("created_at").reset_index(drop=True)

    return df


def add_time_features(df: pd.DataFrame) -> pd.DataFrame:
    """Extract hour/day features from timestamp."""
    out = df.copy()
    out["hour"] = out["created_at"].dt.hour
    out["day_of_week"] = out["created_at"].dt.dayofweek  # Monday=0, Sunday=6
    out["is_weekend"] = (out["day_of_week"] >= 5).astype(int)
    return out


def prepare_ml_dataset(df: pd.DataFrame) -> tuple[pd.DataFrame, pd.Series]:
    """Prepare feature matrix X and target y."""
    feature_cols = ["hour", "day_of_week", "is_weekend"]
    X = df[feature_cols].copy()
    y = df["occupied"].copy()
    return X, y


def train_model(X: pd.DataFrame, y: pd.Series) -> tuple[LinearRegression, dict[str, float]]:
    """Train a simple Linear Regression model with a time-based split."""
    if len(X) < 10:
        raise ValueError("Not enough rows to train. Need at least 10 valid rows.")

    split_idx = int(len(X) * 0.8)
    split_idx = max(1, min(split_idx, len(X) - 1))

    X_train, X_test = X.iloc[:split_idx], X.iloc[split_idx:]
    y_train, y_test = y.iloc[:split_idx], y.iloc[split_idx:]

    model = LinearRegression()
    model.fit(X_train, y_train)

    y_pred = model.predict(X_test)
    y_pred = np.clip(y_pred, 0, 1)

    metrics = {
        "mae": float(mean_absolute_error(y_test, y_pred)),
        "rmse": float(np.sqrt(mean_squared_error(y_test, y_pred))),
        "test_samples": int(len(y_test)),
    }
    return model, metrics


def build_future_features(start_utc: datetime, steps: int = 6) -> pd.DataFrame:
    """Build feature rows for current time + next hours."""
    if start_utc.tzinfo is None:
        start_utc = start_utc.replace(tzinfo=timezone.utc)

    rows: list[dict[str, int | datetime]] = []
    for i in range(steps):
        ts = start_utc + pd.Timedelta(hours=i)
        day_of_week = ts.weekday()
        rows.append(
            {
                "prediction_time": ts,
                "hour": ts.hour,
                "day_of_week": day_of_week,
                "is_weekend": int(day_of_week >= 5),
            }
        )
    return pd.DataFrame(rows)


def predict_from_now(model: LinearRegression, steps: int = 6) -> pd.DataFrame:
    """Predict occupancy probability-like score for current and future hours."""
    now_utc = datetime.now(timezone.utc)
    future = build_future_features(now_utc, steps=steps)

    X_future = future[["hour", "day_of_week", "is_weekend"]]
    preds = model.predict(X_future)
    preds = np.clip(preds, 0, 1)

    future["predicted_occupancy"] = preds
    return future


def main() -> None:
    parser = argparse.ArgumentParser(description="Smart Parking ML starter pipeline")
    parser.add_argument("--data", required=True, help="Path to input CSV dataset")
    parser.add_argument(
        "--save-processed",
        default="",
        help="Optional path to save cleaned+featured dataset as CSV",
    )
    parser.add_argument(
        "--future-steps",
        type=int,
        default=6,
        help="How many hourly predictions from current time (default: 6)",
    )

    args = parser.parse_args()

    csv_path = Path(args.data)

    print("1) Loading dataset...")
    raw_df = load_dataset(csv_path)
    print(f"   Raw rows: {len(raw_df)}")

    print("2) Cleaning data...")
    clean_df = clean_data(raw_df)
    print(f"   Valid rows after cleaning: {len(clean_df)}")

    print("3) Engineering time features...")
    featured_df = add_time_features(clean_df)

    if args.save_processed:
        save_path = Path(args.save_processed)
        save_path.parent.mkdir(parents=True, exist_ok=True)
        featured_df.to_csv(save_path, index=False)
        print(f"   Saved processed dataset to: {save_path}")

    print("4) Preparing ML dataset...")
    X, y = prepare_ml_dataset(featured_df)

    print("5) Training Linear Regression model...")
    model, metrics = train_model(X, y)
    print("   Evaluation metrics:")
    print(f"   - MAE:  {metrics['mae']:.4f}")
    print(f"   - RMSE: {metrics['rmse']:.4f}")
    print(f"   - Test samples: {metrics['test_samples']}")

    print("6) Predicting occupancy from current time...")
    preds = predict_from_now(model, steps=args.future_steps)

    # Optional occupancy label using 0.5 threshold.
    preds["predicted_label"] = (preds["predicted_occupancy"] >= 0.5).astype(int)

    print("\nPredictions (UTC):")
    print(preds[["prediction_time", "predicted_occupancy", "predicted_label"]].to_string(index=False))


if __name__ == "__main__":
    main()
