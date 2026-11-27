"""MySQL connection helper for the ground-control API."""

from __future__ import annotations

from config import load_config


def connect(*, include_database: bool = True):
    try:
        import mysql.connector
    except ImportError as error:
        raise RuntimeError(
            "MySQL Connector/Python is missing. Install ground_control/requirements.txt."
        ) from error

    options = dict(load_config()["mysql"])
    if not include_database:
        options.pop("database")
    connection = mysql.connector.connect(**options)
    cursor = connection.cursor()
    cursor.execute("SET time_zone = '+00:00'")
    cursor.close()
    return connection
