#!/usr/bin/env python3
"""Compile the small, readable Voyager-X86 sequence language to NASM data."""

from __future__ import annotations

import argparse
from pathlib import Path
import sys


OPCODES = {
    "CCS.REPORT": "OP_CCS_REPORT",
    "FDS.SELF_TEST": "OP_FDS_SELFTEST",
    "AACS.STATUS": "OP_AACS_STATUS",
    "RTG.READ_POWER": "OP_RTG_POWER",
    "END": "OP_END",
}


def compile_sequence(source: Path, destination: Path) -> None:
    commands: list[str] = []
    ended = False
    for line_number, raw_line in enumerate(source.read_text(encoding="utf-8").splitlines(), 1):
        command = raw_line.split("#", 1)[0].strip().upper()
        if not command:
            continue
        if ended:
            raise ValueError(f"{source}:{line_number}: command found after END")
        if command not in OPCODES:
            allowed = ", ".join(OPCODES)
            raise ValueError(f"{source}:{line_number}: unknown command {command!r}; expected one of: {allowed}")
        commands.append(OPCODES[command])
        ended = command == "END"

    if not ended:
        raise ValueError(f"{source}: sequence must end with END")
    destination.parent.mkdir(parents=True, exist_ok=True)
    lines = ["; Generated from " + source.as_posix() + "; do not edit."]
    lines.extend("    db " + ", ".join(commands[i : i + 8]) for i in range(0, len(commands), 8))
    destination.write_text("\n".join(lines) + "\n", encoding="ascii")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="human-readable .seq file")
    parser.add_argument("destination", type=Path, help="generated NASM include")
    args = parser.parse_args()
    try:
        compile_sequence(args.source, args.destination)
    except (OSError, ValueError) as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
