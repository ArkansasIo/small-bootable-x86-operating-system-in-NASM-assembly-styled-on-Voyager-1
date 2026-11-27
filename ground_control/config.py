"""Load local ground-control configuration without embedding credentials."""

from __future__ import annotations

import os
from pathlib import Path
import json
import tomllib


ROOT = Path(__file__).resolve().parent


def load_config() -> dict:
    config_path = Path(os.environ.get("VOYAGER_CONFIG", ROOT / "config.toml"))
    with config_path.open("rb") as config_file:
        values = tomllib.load(config_file)

    server = values.get("server", {})
    mysql = values.get("mysql", {})
    return {
        "server": {
            "host": os.environ.get("VOYAGER_HOST", server.get("host", "127.0.0.1")),
            "port": int(os.environ.get("VOYAGER_PORT", server.get("port", 8080))),
        },
        "mysql": {
            "host": os.environ.get("VOYAGER_DB_HOST", mysql.get("host", "127.0.0.1")),
            "port": int(os.environ.get("VOYAGER_DB_PORT", mysql.get("port", 3306))),
            "database": os.environ.get("VOYAGER_DB_NAME", mysql.get("database", "voyager_flight")),
            "user": os.environ.get("VOYAGER_DB_USER", mysql.get("user", "voyager_app")),
            "password": os.environ.get("VOYAGER_DB_PASSWORD", mysql.get("password", "")),
            "connection_timeout": int(mysql.get("connection_timeout", 5)),
        },
    }


def load_flight_config() -> dict:
    config_dir = ROOT / "config"
    names = ("systems", "commands", "navigation", "telemetry")
    return {
        name: json.loads((config_dir / f"{name}.json").read_text(encoding="utf-8"))
        for name in names
    }
