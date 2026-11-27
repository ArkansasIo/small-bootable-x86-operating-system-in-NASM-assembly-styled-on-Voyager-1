"""Synthetic radioisotope power telemetry model."""

import json
from pathlib import Path

from systems.model import SimulationResult


_TELEMETRY = json.loads((Path(__file__).resolve().parents[1] / "config" / "telemetry.json").read_text(encoding="utf-8"))


def simulate(command: str, parameters: dict, current_mode: str) -> SimulationResult:
    if command != "READ_POWER":
        raise ValueError(f"Unsupported RTG command: {command}")
    power = int(_TELEMETRY["rtg_power_watts"])
    return SimulationResult(
        result_text="Synthetic RTG power sample recorded.",
        telemetry_name="electrical_power",
        telemetry_value=str(power),
        units="W",
    )
