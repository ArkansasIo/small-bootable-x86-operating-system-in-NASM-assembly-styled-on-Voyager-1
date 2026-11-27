# Voyager-X86 Ground Control

This is a local ground-side companion for the NASM boot image. It provides a MySQL-backed API and browser dashboard for modeled subsystem status, command history, event records, telemetry records, and navigation solutions. Its controls update simulated records only; the current bare-metal guest has no network stack or link to this service.

## Components

- `database/bootstrap.sql` creates the local database and restricted application user. Replace `CHANGE_ME_LOCALLY` with a private password before running it.
- `database/schema.sql` creates subsystem, telemetry, command, navigation, and event tables.
- `database/seed.sql` inserts the modeled CCS, FDS, AACS, RTG, and NAV systems and one synthetic navigation fix.
- `config.example.toml` documents the settings; `config.toml` is local and ignored by Git.
- `config/systems.json`, `config/commands.json`, `config/navigation.json`, and `config/telemetry.json` define the system catalog, command controls, synthetic navigation values, and telemetry settings.
- `server.py` serves the localhost-only HTTP API and static GUI.
- `service.py` validates the simulated command allowlist and records command effects in MySQL.
- `systems/` contains one command handler per modeled subsystem, plus the shared command-result structure.
- `web/` contains the dashboard files.

## Windows setup

1. Install MySQL Server 8.0 or later and ensure the MySQL service is running.
2. Replace `CHANGE_ME_LOCALLY` in `database/bootstrap.sql` with a private password, then run `Get-Content .\database\bootstrap.sql | mysql.exe -u root -p` from this folder in PowerShell.
3. Copy `config.example.toml` to `config.toml` if needed, and put the same private password in `[mysql].password`.
4. Run `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\setup.ps1` to create `.venv` and install the connector.
5. Run `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\init-db.ps1` to create tables and seed the simulator data.
6. Run `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\start.ps1`, then open `http://127.0.0.1:8080/`.

The service refuses non-loopback bind addresses. Keep MySQL bound to the local machine and do not use this simulator as a spacecraft command system.

## API

- `GET /api/v1/health` - API and MySQL availability
- `GET /api/v1/catalog` - configured systems, controls, and simulated data settings
- `GET /api/v1/systems` - current simulated subsystem states
- `GET /api/v1/telemetry?limit=100` - most recent telemetry records
- `GET /api/v1/events?limit=100` - event recorder entries
- `GET /api/v1/commands?limit=100` - command recorder entries
- `GET /api/v1/navigation/latest` - latest synthetic navigation solution
- `POST /api/v1/commands` - validate, execute in the simulator, and persist a command

Example command body:

```json
{"system_code":"FDS","command":"SET_SAMPLE_RATE","parameters":{"hertz":2},"operator":"local-operator"}
```

Allowed commands are `CCS.REPORT`, `FDS.SELF_TEST`, `FDS.SET_SAMPLE_RATE` (1–10 Hz), `AACS.STATUS`, `AACS.HOLD`, `AACS.TRACK`, `RTG.READ_POWER`, and `NAV.SOLVE`. RTG readings and navigation fixes are explicitly synthetic.
