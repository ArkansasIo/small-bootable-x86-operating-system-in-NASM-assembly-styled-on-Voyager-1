"""Command Computer System simulator."""

from systems.model import SimulationResult


def simulate(command: str, parameters: dict, current_mode: str) -> SimulationResult:
    if command != "REPORT":
        raise ValueError(f"Unsupported CCS command: {command}")
    return SimulationResult(
        result_text="CCS report recorded.",
        telemetry_name="computer_state",
        telemetry_value=f"NOMINAL / {current_mode} (SIMULATED)",
    )
