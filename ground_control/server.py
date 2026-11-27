"""Local HTTP API and dashboard for the Voyager-X86 ground-control simulator."""

from __future__ import annotations

from datetime import date, datetime
from decimal import Decimal
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import sys
from urllib.parse import parse_qs, urlsplit

from config import ROOT, load_config
import service
from database import connect


WEB_ROOT = ROOT / "web"
MAX_BODY_BYTES = 16_384


def json_value(value):
    if isinstance(value, (datetime, date)):
        return value.isoformat()
    if isinstance(value, Decimal):
        return float(value)
    raise TypeError(f"Cannot encode {type(value).__name__} as JSON")


class Handler(BaseHTTPRequestHandler):
    server_version = "VoyagerGroundControl/1.0"

    def log_message(self, format_string, *args):
        print(f"[{self.log_date_time_string()}] {format_string % args}")

    def send_json(self, status: int, payload: dict | list) -> None:
        body = json.dumps(payload, default=json_value, separators=(",", ":")).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def send_file(self, path: Path) -> None:
        resolved = path.resolve()
        if WEB_ROOT.resolve() not in resolved.parents and resolved != WEB_ROOT.resolve():
            self.send_error(403)
            return
        if not resolved.is_file():
            self.send_error(404)
            return
        content_type = {
            ".html": "text/html; charset=utf-8",
            ".css": "text/css; charset=utf-8",
            ".js": "text/javascript; charset=utf-8",
        }.get(resolved.suffix, "application/octet-stream")
        body = resolved.read_bytes()
        self.send_response(200)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("X-Content-Type-Options", "nosniff")
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        parsed = urlsplit(self.path)
        route = parsed.path
        if route == "/":
            self.send_file(WEB_ROOT / "index.html")
            return
        if route == "/api/v1/health":
            try:
                connection = connect()
                cursor = connection.cursor()
                cursor.execute("SELECT 1")
                cursor.fetchone()
                cursor.close()
                connection.close()
                self.send_json(200, {"ok": True, "database": "connected", "mode": "SIMULATED"})
            except Exception as error:
                self.send_json(503, {"ok": False, "database": "unavailable", "error": str(error)})
            return
        if route == "/api/v1/catalog":
            self.respond_with(service.catalog)
        elif route == "/api/v1/systems":
            self.respond_with(lambda: service.systems())
        elif route == "/api/v1/telemetry":
            self.respond_with(lambda: service.telemetry(self.query_limit(parsed.query)))
        elif route == "/api/v1/events":
            self.respond_with(lambda: service.events(self.query_limit(parsed.query)))
        elif route == "/api/v1/commands":
            self.respond_with(lambda: service.commands(self.query_limit(parsed.query)))
        elif route == "/api/v1/navigation/latest":
            self.respond_with(lambda: service.latest_navigation())
        elif route.startswith("/assets/"):
            self.send_file(WEB_ROOT / route.removeprefix("/assets/"))
        else:
            self.send_error(404)

    @staticmethod
    def query_limit(query: str) -> int:
        values = parse_qs(query).get("limit", ["100"])
        try:
            return max(1, min(250, int(values[0])))
        except ValueError:
            return 100

    def respond_with(self, operation) -> None:
        try:
            self.send_json(200, operation())
        except Exception as error:
            self.send_json(503, {"error": str(error)})

    def do_POST(self):
        if urlsplit(self.path).path != "/api/v1/commands":
            self.send_error(404)
            return
        try:
            content_length = int(self.headers.get("Content-Length", "0"))
            if content_length < 1 or content_length > MAX_BODY_BYTES:
                self.send_json(413, {"error": "Request body must be between 1 and 16384 bytes."})
                return
            request = json.loads(self.rfile.read(content_length))
            if not isinstance(request, dict):
                raise ValueError("Request body must be a JSON object.")
            result = service.record_command(request)
            self.send_json(201, result)
        except (json.JSONDecodeError, UnicodeDecodeError):
            self.send_json(400, {"error": "Request body must contain valid UTF-8 JSON."})
        except ValueError as error:
            self.send_json(400, {"error": str(error)})
        except Exception as error:
            self.send_json(503, {"error": str(error)})


def main() -> int:
    try:
        config = load_config()
        host, port = config["server"]["host"], config["server"]["port"]
        if host not in {"127.0.0.1", "localhost", "::1"}:
            raise ValueError("The ground-control API only binds to localhost.")
        server = ThreadingHTTPServer((host, port), Handler)
    except Exception as error:
        print(f"Ground-control startup failed: {error}", file=sys.stderr)
        return 1

    print(f"Ground-control dashboard: http://{host}:{port}/")
    print("Simulation mode only. API is bound to localhost.")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nStopping ground-control server.")
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
