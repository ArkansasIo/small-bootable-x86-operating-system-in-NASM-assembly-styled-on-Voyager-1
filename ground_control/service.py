"""Ground-side simulated controls and flight-data record access."""

from __future__ import annotations

import json
from typing import Any

from config import load_flight_config
from database import connect
from systems import HANDLERS


def catalog() -> dict:
    return load_flight_config()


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
        "FROM subsystems"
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
    flight_config = load_flight_config()
    command_defs = flight_config["commands"]["systems"]
    system_defs = {item["system_code"]: item for item in flight_config["systems"]["systems"]}
    allowed = {item["name"] for item in command_defs.get(system_code, [])}
    if system_code not in HANDLERS or system_code not in system_defs or command_name not in allowed:
        raise ValueError("That system command is not in the simulated command allowlist.")
    if not isinstance(parameters, dict):
        raise ValueError("parameters must be a JSON object.")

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
        result = HANDLERS[system_code].simulate(command_name, parameters, subsystem["mode"])

        cursor.execute(
            "INSERT INTO command_records "
            "(system_code, command_name, parameters, operator_name, command_state, result_text, completed_at) "
            "VALUES (%s, %s, %s, %s, 'EXECUTED', %s, CURRENT_TIMESTAMP(3))",
            (system_code, command_name, json.dumps(parameters), operator_name, result.result_text),
        )
        command_id = cursor.lastrowid
        if result.mode is None:
            cursor.execute(
                "UPDATE subsystems SET command_count = command_count + 1, last_error = NULL "
                "WHERE system_code = %s",
                (system_code,),
            )
        else:
            cursor.execute(
                "UPDATE subsystems SET mode = %s, command_count = command_count + 1, last_error = NULL "
                "WHERE system_code = %s",
                (result.mode, system_code),
            )

        telemetry_config = flight_config["telemetry"]
        cursor.execute(
            "INSERT INTO telemetry_records "
            "(system_code, parameter_name, value_text, units, quality, source) "
            "VALUES (%s, %s, %s, %s, %s, %s)",
            (system_code, result.telemetry_name, result.telemetry_value, result.units,
             telemetry_config["default_quality"], telemetry_config["default_source"]),
        )
        cursor.execute(
            "INSERT INTO event_records (system_code, severity, event_code, message, details) "
            "VALUES (%s, 'INFO', %s, %s, %s)",
            (system_code, command_name, result.result_text, json.dumps({"command_id": command_id})),
        )
        if result.navigation_solution is not None:
            solution = result.navigation_solution
            cursor.execute(
                "INSERT INTO navigation_solutions "
                "(reference_frame, position_x_km, position_y_km, position_z_km, "
                "velocity_x_km_s, velocity_y_km_s, velocity_z_km_s, attitude_qw, attitude_qx, "
                "attitude_qy, attitude_qz, quality, source) "
                "VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)",
                (solution["reference_frame"], solution["position_x_km"], solution["position_y_km"],
                 solution["position_z_km"], solution["velocity_x_km_s"], solution["velocity_y_km_s"],
                 solution["velocity_z_km_s"], solution["attitude_qw"], solution["attitude_qx"],
                 solution["attitude_qy"], solution["attitude_qz"], solution["quality"], solution["source"]),
            )
        connection.commit()
        cursor.close()
        return {
            "command_id": command_id,
            "system_code": system_code,
            "command": command_name,
            "state": "EXECUTED",
            "result": result.result_text,
            "quality": telemetry_config["default_quality"],
        }
    except Exception:
        connection.rollback()
        raise
    finally:
        connection.close()
