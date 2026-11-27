"""Common result structure returned by subsystem simulation handlers."""

from dataclasses import dataclass
from typing import Any


@dataclass(frozen=True)
class SimulationResult:
    result_text: str
    telemetry_name: str
    telemetry_value: str
    units: str = ""
    mode: str | None = None
    navigation_solution: dict[str, Any] | None = None
