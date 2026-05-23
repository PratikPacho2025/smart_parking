"""
Realtime Smart Parking API.

- Trains a simple model from local CSV data.
- Serves realtime occupancy predictions.
- Accepts incoming sensor events with validation.
- Exposes current sensor state for Flutter polling.

Run:
    python scripts/realtime_ml_api.py --data scripts/SPSIRDATA.csv --port 8765
"""

from __future__ import annotations

import argparse
import json
from dataclasses import dataclass
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from threading import RLock
from typing import Any
from urllib.parse import parse_qs, urlparse

import numpy as np
import pandas as pd
from sklearn.linear_model import LinearRegression

REQUIRED_COLUMNS = ["created_at", "field2"]
LIVE_SLOT_IDS = {"A01", "A02"}
LIVE_EVENTS_FILE = Path(__file__).with_name("live_sensor_events.csv")


@dataclass
class RealtimeState:
    model: LinearRegression
    historical_data: pd.DataFrame
    live_events_file: Path
    total_slots: int
    slot_state: dict[str, int]
    training_lock: RLock
    training_source: str = "historical_csv_plus_live_sensor"
    last_trained_at: datetime | None = None
    historical_rows: int = 0
    live_rows: int = 0


def _json_response(handler: BaseHTTPRequestHandler, status: int, payload: dict[str, Any]) -> None:
    encoded = json.dumps(payload).encode("utf-8")
    handler.send_response(status)
    handler.send_header("Content-Type", "application/json; charset=utf-8")
    handler.send_header("Content-Length", str(len(encoded)))
    handler.send_header("Access-Control-Allow-Origin", "*")
    handler.send_header("Access-Control-Allow-Methods", "GET,POST,OPTIONS")
    handler.send_header("Access-Control-Allow-Headers", "Content-Type")
    handler.end_headers()
    handler.wfile.write(encoded)


def _normalize_timestamp_column(df: pd.DataFrame) -> pd.DataFrame:
    out = df.copy()
    if "created_at" not in out.columns and "timestamp" in out.columns:
        out = out.rename(columns={"timestamp": "created_at"})
    return out


def load_historical_data(csv_path: Path) -> pd.DataFrame:
    if not csv_path.exists():
        raise FileNotFoundError(f"Dataset not found: {csv_path}")

    df = pd.read_csv(csv_path)
    df = _normalize_timestamp_column(df)
    missing = [col for col in REQUIRED_COLUMNS if col not in df.columns]
    if missing:
        raise ValueError(f"Missing columns: {missing}")

    df = df[REQUIRED_COLUMNS].copy()
    df["created_at"] = pd.to_datetime(df["created_at"], errors="coerce", utc=True)
    df["occupied"] = pd.to_numeric(df["field2"], errors="coerce")
    df = df.dropna(subset=["created_at", "occupied"])
    df = df[df["occupied"].isin([0, 1])].copy()

    if df.empty:
        raise ValueError("Historical dataset has no valid rows")

    df["slot_id"] = "historical"
    df["source"] = "historical_csv"
    df["sample_weight"] = 1.0
    return df.reset_index(drop=True)


def load_live_events(live_events_file: Path) -> pd.DataFrame:
    if not live_events_file.exists():
        return pd.DataFrame(
            columns=["created_at", "occupied", "slot_id", "distance_cm", "source", "sample_weight"],
        )

    df = pd.read_csv(live_events_file)
    df = _normalize_timestamp_column(df)
    expected = {"created_at", "occupied", "slot_id"}
    missing = sorted(expected.difference(df.columns))
    if missing:
        raise ValueError(f"Live events file is missing columns: {missing}")

    df = df.copy()
    df["created_at"] = pd.to_datetime(df["created_at"], errors="coerce", utc=True)
    df["occupied"] = pd.to_numeric(df["occupied"], errors="coerce")
    df["slot_id"] = df["slot_id"].map(normalize_slot_id)
    if "distance_cm" in df.columns:
        df["distance_cm"] = pd.to_numeric(df["distance_cm"], errors="coerce")
    else:
        df["distance_cm"] = np.nan

    df = df.dropna(subset=["created_at", "occupied", "slot_id"]).copy()
    df = df[df["occupied"].isin([0, 1])].copy()
    df = df[df["slot_id"].isin(LIVE_SLOT_IDS)].copy()
    if df.empty:
        return pd.DataFrame(
            columns=["created_at", "occupied", "slot_id", "distance_cm", "source", "sample_weight"],
        )

    df["source"] = "live_sensor"
    df["sample_weight"] = 2.0
    return df.reset_index(drop=True)


def build_training_frame(historical_df: pd.DataFrame, live_df: pd.DataFrame) -> pd.DataFrame:
    frames = [historical_df]
    if not live_df.empty:
        frames.append(live_df)

    combined = pd.concat(frames, ignore_index=True, sort=False)
    combined = combined.dropna(subset=["created_at", "occupied"]).copy()
    combined = combined[combined["occupied"].isin([0, 1])].copy()
    combined = combined.sort_values("created_at").reset_index(drop=True)

    combined["hour"] = combined["created_at"].dt.hour
    combined["day_of_week"] = combined["created_at"].dt.dayofweek
    combined["is_weekend"] = (combined["day_of_week"] >= 5).astype(int)
    combined["sample_weight"] = pd.to_numeric(combined["sample_weight"], errors="coerce").fillna(1.0)
    return combined


def train_model(training_df: pd.DataFrame) -> tuple[LinearRegression, dict[str, Any]]:
    if len(training_df) < 10:
        raise ValueError("Need at least 10 valid rows to train")

    X = training_df[["hour", "day_of_week", "is_weekend"]]
    y = training_df["occupied"]
    sample_weight = training_df["sample_weight"]

    model = LinearRegression()
    model.fit(X, y, sample_weight=sample_weight)

    metrics: dict[str, Any] = {
        "historical_rows": int((training_df["source"] == "historical_csv").sum()) if "source" in training_df.columns else 0,
        "live_rows": int((training_df["source"] == "live_sensor").sum()) if "source" in training_df.columns else 0,
        "total_rows": int(len(training_df)),
        "trained_on": "historical_csv_plus_live_sensor",
    }
    return model, metrics


def refresh_model_from_sources(state: RealtimeState) -> dict[str, Any]:
    with state.training_lock:
        live_df = load_live_events(state.live_events_file)
        training_df = build_training_frame(state.historical_data, live_df)
        model, metrics = train_model(training_df)

        state.model = model
        state.last_trained_at = datetime.now(timezone.utc)
        state.training_source = metrics["trained_on"]
        state.historical_rows = metrics["historical_rows"]
        state.live_rows = metrics["live_rows"]
        return metrics


def append_live_event(
    live_events_file: Path,
    *,
    slot_id: str,
    occupied: int,
    timestamp: datetime,
    distance_cm: float | None = None,
) -> None:
    live_events_file.parent.mkdir(parents=True, exist_ok=True)
    is_new_file = not live_events_file.exists()
    row = {
        "created_at": timestamp.isoformat(),
        "occupied": int(occupied),
        "slot_id": slot_id,
        "distance_cm": distance_cm,
    }
    pd.DataFrame([row]).to_csv(live_events_file, mode="a", index=False, header=is_new_file)


def build_prediction_rows(model: LinearRegression, steps: int) -> list[dict[str, Any]]:
    now = datetime.now(timezone.utc)
    rows: list[dict[str, Any]] = []
    for i in range(steps):
        ts = now + pd.Timedelta(hours=i)
        feature = np.array(
            [[ts.hour, ts.weekday(), int(ts.weekday() >= 5)]],
            dtype=np.float64,
        )
        pred = model.predict(feature)[0]
        occupancy_pct = int(round(float(np.clip(pred, 0.0, 1.0) * 100)))
        rows.append(
            {
                "hour": f"{ts.hour:02d}",
                "occupancy": occupancy_pct,
                "timestamp": ts.isoformat(),
            }
        )
    return rows


def normalize_occupied(value: Any) -> int | None:
    if isinstance(value, bool):
        return int(value)
    if isinstance(value, (int, float)):
        as_int = int(value)
        return as_int if as_int in (0, 1) else None
    if isinstance(value, str):
        lowered = value.strip().lower()
        if lowered in {"1", "true", "occupied", "high"}:
            return 1
        if lowered in {"0", "false", "free", "available", "low"}:
            return 0
    return None


def normalize_slot_id(value: Any) -> str | None:
    if not isinstance(value, str):
        return None
    slot_id = value.strip().upper()
    if not slot_id:
        return None
    return slot_id


class SmartParkingHandler(BaseHTTPRequestHandler):
    state: RealtimeState

    def do_OPTIONS(self) -> None:  # noqa: N802
        _json_response(self, 200, {"ok": True})

    def do_GET(self) -> None:  # noqa: N802
        parsed = urlparse(self.path)

        if parsed.path == "/health":
            _json_response(self, 200, {"status": "ok", "utc": datetime.now(timezone.utc).isoformat()})
            return

        if parsed.path == "/predictions":
            query = parse_qs(parsed.query)
            steps_raw = query.get("steps", ["24"])[0]
            try:
                steps = max(1, min(int(steps_raw), 72))
            except ValueError:
                steps = 24

            predictions = build_prediction_rows(self.state.model, steps)
            _json_response(
                self,
                200,
                {
                    "predictions": predictions,
                    "trained_on": self.state.training_source,
                    "historical_rows": self.state.historical_rows,
                    "live_rows": self.state.live_rows,
                    "rows": len(predictions),
                },
            )
            return

        if parsed.path == "/sensor-state":
            slots = [
                {"slot_id": slot_id, "occupied": occupied}
                for slot_id, occupied in sorted(self.state.slot_state.items())
            ]
            occupied_count = sum(1 for _, occupied in self.state.slot_state.items() if occupied == 1)
            _json_response(
                self,
                200,
                {
                    "slots": slots,
                    "counts": {
                        "total": self.state.total_slots,
                        "occupied": occupied_count,
                        "available": self.state.total_slots - occupied_count,
                    },
                    "updated_at": datetime.now(timezone.utc).isoformat(),
                },
            )
            return

        _json_response(self, 404, {"error": "Not found"})

    def do_POST(self) -> None:  # noqa: N802
        parsed = urlparse(self.path)
        if parsed.path != "/sensor-event":
            _json_response(self, 404, {"error": "Not found"})
            return

        content_length = int(self.headers.get("Content-Length", "0"))
        if content_length <= 0:
            _json_response(self, 400, {"error": "Request body is required"})
            return

        try:
            payload = json.loads(self.rfile.read(content_length).decode("utf-8"))
        except Exception:
            _json_response(self, 400, {"error": "Invalid JSON body"})
            return

        slot_id = normalize_slot_id(payload.get("slot_id"))
        occupied = normalize_occupied(payload.get("occupied"))

        if slot_id is None:
            _json_response(self, 400, {"error": "slot_id must be a non-empty string"})
            return
        if occupied is None:
            _json_response(self, 400, {"error": "occupied must be 0/1, bool, or occupied/free text"})
            return

        if slot_id not in LIVE_SLOT_IDS:
            _json_response(
                self,
                400,
                {"error": "Only A01 and A02 are accepted for live ML training"},
            )
            return

        distance_cm = payload.get("distance_cm")
        if distance_cm is not None:
            try:
                distance_val = float(distance_cm)
                if distance_val < 0:
                    raise ValueError("distance must be >= 0")
            except Exception:
                _json_response(self, 400, {"error": "distance_cm must be a non-negative number"})
                return

        self.state.slot_state[slot_id] = occupied

        append_live_event(
            self.state.live_events_file,
            slot_id=slot_id,
            occupied=occupied,
            timestamp=datetime.now(timezone.utc),
            distance_cm=float(distance_cm) if distance_cm is not None else None,
        )

        try:
            metrics = refresh_model_from_sources(self.state)
        except Exception as exc:
            _json_response(self, 500, {"error": f"Model refresh failed: {exc}"})
            return

        _json_response(
            self,
            200,
            {
                "accepted": True,
                "slot_id": slot_id,
                "occupied": occupied,
                "trained_on": metrics["trained_on"],
                "total_rows": metrics["total_rows"],
                "updated_at": datetime.now(timezone.utc).isoformat(),
            },
        )

    def log_message(self, fmt: str, *args: Any) -> None:
        # Keep API logs concise in student terminal.
        print(f"[api] {self.address_string()} - {fmt % args}")


def build_initial_slot_state(total_slots: int) -> dict[str, int]:
    state: dict[str, int] = {}
    for i in range(1, total_slots + 1):
        slot_id = f"A{i:02d}"
        state[slot_id] = 1 if i % 3 == 0 else 0
    return state


def main() -> None:
    parser = argparse.ArgumentParser(description="Smart Parking realtime API")
    parser.add_argument("--data", required=True, help="Path to local CSV used for training")
    parser.add_argument("--port", type=int, default=8765, help="HTTP port (default: 8765)")
    parser.add_argument("--slots", type=int, default=24, help="Total parking slots (default: 24)")
    args = parser.parse_args()

    historical_data = load_historical_data(Path(args.data))
    initial_training_df = build_training_frame(historical_data, pd.DataFrame())
    initial_model, initial_metrics = train_model(initial_training_df)
    state = RealtimeState(
        model=initial_model,
        historical_data=historical_data,
        live_events_file=LIVE_EVENTS_FILE,
        total_slots=max(1, args.slots),
        slot_state=build_initial_slot_state(max(1, args.slots)),
        training_lock=RLock(),
        training_source=initial_metrics["trained_on"],
        historical_rows=int(len(historical_data)),
        live_rows=0,
    )
    state.last_trained_at = datetime.now(timezone.utc)
    state.historical_rows = initial_metrics["historical_rows"]
    state.live_rows = initial_metrics["live_rows"]

    try:
        refresh_model_from_sources(state)
    except Exception:
        # Keep startup usable even if the live event log is absent or malformed.
        pass

    SmartParkingHandler.state = state
    server = ThreadingHTTPServer(("0.0.0.0", args.port), SmartParkingHandler)

    print(f"Realtime API started on http://127.0.0.1:{args.port}")
    print("Endpoints: /health, /predictions, /sensor-state, /sensor-event")
    server.serve_forever()


if __name__ == "__main__":
    main()
