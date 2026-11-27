"""Create the Voyager-X86 MySQL schema and insert demo ground-state records."""

from pathlib import Path

from database import connect


def run_sql_file(cursor, path: Path) -> None:
    statements = [statement.strip() for statement in path.read_text(encoding="utf-8").split(";")]
    for statement in statements:
        if statement:
            cursor.execute(statement)


def main() -> None:
    database_dir = Path(__file__).resolve().parent / "database"
    connection = connect(include_database=False)
    try:
        cursor = connection.cursor()
        run_sql_file(cursor, database_dir / "schema.sql")
        run_sql_file(cursor, database_dir / "seed.sql")
        connection.commit()
        cursor.close()
    finally:
        connection.close()
    print("Voyager flight database initialized.")


if __name__ == "__main__":
    main()
