"""Ground-side simulated controls and flight-data record access."""

from __future__ import annotations

import json
from typing import Any

from database import connect


COMMANDS = {
    "CCS": {"REPORT"},
    "FDS": {"SELF_TEST", "SET_SAMPLE_RATE"},
    "AACS": {"STATUS", "HOLD", "TRACK"},
    "RTG": {"READ_POWER"},
    "NAV": {"SOLVE"},
}


def _rows(query: str, parameters: tuple = ()) -> list[dict[str, Any]]:
    connection = connect()
    try:
        cursor = connection.cursor(dictionary=True)
        cursor.execute(query, parameters)
        result = cursor.fetchall()
        cursor.close()
        return result
    finally:
        connection.close()


def systems() -> list[dict[str, Any]]:
    return _rows(
        "SELECT system_code, display_name, state, mode, command_count, last_error, updated_at "
        "FROM subsystems ORDER BY FIELD(system_code, 'CCS', 'FDS', 'AACS', 'RTG', 'NAV')"
    )


def telemetry(limit: int = 100) -> list[dict[str, Any]]:
    return _rows(
        "SELECT record_id, system_code, parameter_name, value_text, units, quality, source, recorded_at "
        "FROM telemetry_records ORDER BY recorded_at DESC LIMIT %s",
        (limit,),
    )


def events(limit: int = 100) -> list[dict[str, Any]]:
    return _rows(
        "SELECT event_id, system_code, severity, event_code, message, details, occurred_at "
        "FROM event_records ORDER BY occurred_at DESC LIMIT %s",
        (limit,),
    )


def commands(limit: int = 100) -> list[dict[str, Any]]:
    return _rows(
        "SELECT command_id, system_code, command_name, parameters, operator_name, command_state, "
        "result_text, issued_at, completed_at FROM command_records ORDER BY issued_at DESC LIMIT %s",
        (limit,),
    )


def latest_navigation() -> dict[str, Any] | None:
    result = _rows(
        "SELECT solution_id, reference_frame, position_x_km, position_y_km, position_z_km, "
        "velocity_x_km_s, velocity_y_km_s, velocity_z_km_s, attitude_qw, attitude_qx, "
        "attitude_qy, attitude_qz, quality, source, solved_at "
        "FROM navigation_solutions ORDER BY solved_at DESC LIMIT 1"
    )
    return result[0] if result else None


def record_command(request: dict[str, Any]) -> dict[str, Any]:
    system_code = str(request.get("system_code", "")).upper()
    command_name = str(request.get("command", "")).upper()
    parameters = request.get("parameters", {})
    operator_name = str(request.get("operator", "local-operator"))[:80]
    if system_code not in COMMANDS or command_name not in COMMANDS[system_code]:
        raise ValueError("That system command is not in the simulated command allowlist.")
    if not isinstance(parameters, dict):
        raise ValueError("parameters must be a JSON object.")

    mode: str | None = None
    metric_name: str
    metric_value: str
    metric_units = ""
    if (system_code, command_name) == ("CCS", "REPORT"):
        metric_name, metric_value = "computer_state", "NOMINAL (SIMULATED)"
        result_text = "CCS report recorded."
    elif (system_code, command_name) == ("FDS", "SELF_TEST"):
        metric_name, metric_value = "self_test", "PASS (SIMULATED)"
        result_text = "FDS self-test passed in the simulator."
    elif (system_code, command_name) == ("FDS", "SET_SAMPLE_RATE"):
        try:
            rate = int(parameters.get("hertz"))
        except (TypeError, ValueError) as error:
            raise ValueError("SET_SAMPLE_RATE requires integer parameters.hertz from 1 to 10.") from error
        if not 1 <= rate <= 10:
            raise ValueError("SET_SAMPLE_RATE hertz must be from 1 to 10.")
        metric_name, metric_value, metric_units = "sample_rate", str(rate), "Hz"
        result_text = f"FDS simulated sample rate set to {rate} Hz."
    elif (system_code, command_name) == ("AACS", "STATUS"):
        metric_name, metric_value = "attitude_mode", "CURRENT MODE"
        result_text = "AACS status sampled."
    elif (system_code, command_name) == ("AACS", "HOLD"):
        mode, metric_name, metric_value = "HOLD", "control_mode", "HOLD"
        result_text = "AACS entered simulated HOLD mode."
    elif (system_code, command_name) == ("AACS", "TRACK"):
        mode, metric_name, metric_value = "TRACK", "control_mode", "TRACK"
        result_text = "AACS entered simulated TRACK mode."
    elif (system_code, command_name) == ("RTG", "READ_POWER"):
        metric_name, metric_value, metric_units = "electrical_power", "470", "W"
        result_text = "Simulated RTG power sample recorded."
    else:  # NAV.SOLVE
        metric_name, metric_value = "navigation_solution", "NEW SIMULATED FIX"
        result_text = "Synthetic navigation solution generated."

    connection = connect()
    try:
        connection.start_transaction()
        cursor = connection.cursor(dictionary=True)
        cursor.execute(
            "SELECT system_code, mode FROM subsystems WHERE system_code = %s FOR UPDATE",
            (system_code,),
        )
        subsystem = cursor.fetchone()
        if subsystem is None:
            raise ValueError("The requested subsystem has not been initialized in the database.")
        if (system_code, command_name) == ("AACS", "STATUS"):
            metric_value = subsystem["mode"]
            result_text = f"AACS status sampled: current mode is {metric_value}."

        cursor.execute(
            "INSERT INTO command_records "
            "(system_code, command_name, parameters, operator_name, command_state, result_text, completed_at) "
            "VALUES (%s, %s, %s, %s, 'EXECUTED', %s, CURRENT_TIMESTAMP(3))",
            (system_code, command_name, json.dumps(parameters), operator_name, result_text),
        )
        command_id = cursor.lastrowid
        if mode is None:
            cursor.execute(
                "UPDATE subsystems SET command_count = command_count + 1, last_error = NULL "
                "WHERE system_code = %s",
                (system_code,),
            )
        else:
            cursor.execute(
                "UPDATE subsystems SET mode = %s, command_count = command_count + 1, last_error = NULL "
                "WHERE system_code = %s",
                (mode, system_code),
            )
        cursor.execute(
            "INSERT INTO telemetry_records "
            "(system_code, parameter_name, value_text, units, quality) "
            "VALUES (%s, %s, %s, %s, 'SIMULATED')",
            (system_code, metric_name, metric_value, metric_units),
        )
        cursor.execute(
            "INSERT INTO event_records (system_code, severity, event_code, message, details) "
            "VALUES (%s, 'INFO', %s, %s, %s)",
            (system_code, command_name, result_text, json.dumps({"command_id": command_id})),
        )
        if command_name == "SOLVE":
            cursor.execute(
                "INSERT INTO navigation_solutions "
                "(position_x_km, position_y_km, position_z_km, velocity_x_km_s, velocity_y_km_s, "
                "velocity_z_km_s, attitude_qw, attitude_qx, attitude_qy, attitude_qz, quality, source) "
                "VALUES (1.8e10, -2.1e10, 8.0e9, 9.2, 11.1, -2.4, 1, 0, 0, 0, 'GOOD', 'simulated-star-tracker')"
            )
        connection.commit()
        cursor.close()
        return {
            "command_id": command_id,
            "system_code": system_code,
            "command": command_name,
            "state": "EXECUTED",
            "result": result_text,
            "quality": "SIMULATED",
        }
    except Exception:
        connection.rollback()
        raise
    finally:
        connection.close()
