#!/usr/bin/env python3
"""Validate a ROM profile TOML file (schema v1)."""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

try:
    import tomllib
except ImportError:  # pragma: no cover
    import tomli as tomllib  # type: ignore


REQUIRED_META = ("schema_version", "platform", "game", "language", "kind")
REQUIRED_DATA = ("root",)


def validate_profile(path: Path) -> list[str]:
    errors: list[str] = []
    text = path.read_text(encoding="utf-8")
    try:
        doc = tomllib.loads(text)
    except Exception as exc:  # noqa: BLE001
        return [f"toml parse error: {exc}"]

    meta = doc.get("meta")
    if not isinstance(meta, dict):
        errors.append("missing [meta] table")
    else:
        for key in REQUIRED_META:
            if key not in meta:
                errors.append(f"meta.{key} missing")
        if meta.get("schema_version", 1) != 1:
            errors.append("meta.schema_version must be 1 for this validator")

    data = doc.get("data")
    if not isinstance(data, dict):
        errors.append("missing [data] table")
    else:
        for key in REQUIRED_DATA:
            if key not in data:
                errors.append(f"data.{key} missing")

    ram = doc.get("ram")
    if ram is not None and isinstance(ram, dict):
        for key in ram:
            if not str(key).startswith("RAM_"):
                errors.append(f"ram.{key}: key should start with RAM_")

    return errors


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate ROM profile TOML")
    parser.add_argument("--profile", required=True, type=Path, help="Path to .toml file")
    args = parser.parse_args()
    path = args.profile.resolve()
    if not path.is_file():
        print(f"error: not a file: {path}", file=sys.stderr)
        return 2

    errors = validate_profile(path)
    if errors:
        print(f"FAIL {path}")
        for err in errors:
            print(f"  - {err}")
        return 1

    print(f"OK {path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
