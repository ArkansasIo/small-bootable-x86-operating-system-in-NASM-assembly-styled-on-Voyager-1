"""Attitude and Articulation Control simulator."""

from systems.model import SimulationResult


def simulate(command: str, parameters: dict, current_mode: str) -> SimulationResult:
    if command == "STATUS":
        return SimulationResult(
            result_text=f"AACS status sampled: current mode is {current_mode}.",
            telemetry_name="control_mode",
            telemetry_value=current_mode,
        )
    if command in {"HOLD", "TRACK"}:
        return SimulationResult(
            result_text=f"AACS entered simulated {command} mode.",
            telemetry_name="control_mode",
            telemetry_value=command,
            mode=command,
        )
    raise ValueError(f"Unsupported AACS command: {command}")
