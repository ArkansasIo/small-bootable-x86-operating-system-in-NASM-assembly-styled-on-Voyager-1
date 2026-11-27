"""Synthetic navigation solution generator."""

import json
from pathlib import Path

from systems.model import SimulationResult


_NAVIGATION = json.loads((Path(__file__).resolve().parents[1] / "config" / "navigation.json").read_text(encoding="utf-8"))


def simulate(command: str, parameters: dict, current_mode: str) -> SimulationResult:
    if command != "SOLVE":
        raise ValueError(f"Unsupported NAV command: {command}")
    solution = dict(_NAVIGATION["demo_solution"])
    solution["reference_frame"] = _NAVIGATION["reference_frame"]
    return SimulationResult(
        result_text="Synthetic navigation solution generated.",
        telemetry_name="navigation_solution",
        telemetry_value="NEW SIMULATED FIX",
        navigation_solution=solution,
    )
