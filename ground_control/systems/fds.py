"""Flight Data System simulator and sample-rate control."""

from systems.model import SimulationResult


def simulate(command: str, parameters: dict, current_mode: str) -> SimulationResult:
    if command == "SELF_TEST":
        return SimulationResult(
            result_text="FDS self-test passed in the simulator.",
            telemetry_name="self_test",
            telemetry_value="PASS (SIMULATED)",
        )
    if command == "SET_SAMPLE_RATE":
        rate_value = parameters.get("hertz")
        if isinstance(rate_value, bool) or not isinstance(rate_value, int) or not 1 <= rate_value <= 10:
            raise ValueError("SET_SAMPLE_RATE requires integer parameters.hertz from 1 to 10.")
        return SimulationResult(
            result_text=f"FDS simulated sample rate set to {rate_value} Hz.",
            telemetry_name="sample_rate",
            telemetry_value=str(rate_value),
            units="Hz",
        )
    raise ValueError(f"Unsupported FDS command: {command}")
