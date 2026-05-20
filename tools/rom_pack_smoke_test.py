#!/usr/bin/env python3
"""
Minimal regression checks for a ROM pack.

Pipeline role:
  1) run structural validation (same rules as rom_pack_validate.py)
  2) run lightweight content checks for memory/chars packs
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path
from typing import Dict, List


SCRIPT_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(SCRIPT_DIR))

from rom_pack_validate import validate_pack  # noqa: E402


RAM_SYMBOL_RE = re.compile(r"\bRAM_[A-Z0-9_]+\b")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Run ROM pack smoke tests.")
    parser.add_argument("--data-root", default="data", help="Data root path.")
    parser.add_argument("--game", required=True, help="Game pack, e.g. emerald.")
    parser.add_argument("--lang", required=True, help="Language pack, e.g. en.")
    parser.add_argument(
        "--platform",
        choices=["gba", "gb"],
        default="gba",
        help="Platform profile (default: gba).",
    )
    parser.add_argument(
        "--min-ram-symbols",
        type=int,
        default=3,
        help="Minimum RAM_* symbol count in memory.lua (default: 3).",
    )
    parser.add_argument(
        "--require-symbol",
        action="append",
        default=[],
        help="Required symbol name to assert in memory.lua (repeatable).",
    )
    parser.add_argument(
        "--json-out",
        help="Optional JSON output file.",
    )
    return parser.parse_args()


def read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8", errors="replace")


def count_non_comment_lines(text: str) -> int:
    count = 0
    for line in text.splitlines():
        s = line.strip()
        if not s or s.startswith("--"):
            continue
        count += 1
    return count


def run_smoke_checks(
    data_root: Path,
    game: str,
    lang: str,
    platform: str,
    min_ram_symbols: int,
    required_symbols: List[str],
) -> Dict[str, object]:
    result: Dict[str, object] = {
        "ok": True,
        "checks": [],
        "warnings": [],
        "errors": [],
    }

    report = validate_pack(data_root=data_root, game=game, lang=lang, platform=platform)
    result["validate_report"] = report.__dict__

    if not report.ok:
        result["ok"] = False
        result["errors"].append("validate_pack failed; smoke checks skipped.")
        return result

    base = data_root / "game" / game / lang
    memory_lua = base / "memory.lua"
    chars_lua = base / "chars.lua"

    memory_text = read_text(memory_lua)
    chars_text = read_text(chars_lua)

    ram_symbols = sorted(set(RAM_SYMBOL_RE.findall(memory_text)))
    result["checks"].append(
        {
            "name": "memory_ram_symbol_count",
            "actual": len(ram_symbols),
            "expected_min": min_ram_symbols,
            "ok": len(ram_symbols) >= min_ram_symbols,
        }
    )
    if len(ram_symbols) < min_ram_symbols:
        result["ok"] = False
        result["errors"].append(
            f"memory.lua RAM_* symbols too few: {len(ram_symbols)} < {min_ram_symbols}"
        )

    for sym in required_symbols:
        found = sym in memory_text
        result["checks"].append(
            {"name": "required_symbol", "symbol": sym, "ok": found}
        )
        if not found:
            result["ok"] = False
            result["errors"].append(f"missing required symbol in memory.lua: {sym}")

    chars_payload_lines = count_non_comment_lines(chars_text)
    result["checks"].append(
        {
            "name": "chars_payload_lines",
            "actual": chars_payload_lines,
            "expected_min": 1,
            "ok": chars_payload_lines >= 1,
        }
    )
    if chars_payload_lines < 1:
        result["ok"] = False
        result["errors"].append("chars.lua appears empty (no non-comment lines).")

    maps_file = base / "maps.lua"
    if maps_file.exists():
        maps_lines = count_non_comment_lines(read_text(maps_file))
        if maps_lines < 1:
            result["warnings"].append("maps.lua exists but appears mostly empty.")

    sprites_file = base / "sprites.lua"
    if sprites_file.exists():
        sprites_lines = count_non_comment_lines(read_text(sprites_file))
        if sprites_lines < 1:
            result["warnings"].append("sprites.lua exists but appears mostly empty.")

    result["ram_symbol_sample"] = ram_symbols[:20]
    return result


def print_result(result: Dict[str, object]) -> None:
    print("ROM Pack Smoke Test")
    print(f"- status : {'PASS' if result['ok'] else 'FAIL'}")

    checks = result.get("checks", [])
    if checks:
        print("\nChecks:")
        for item in checks:
            print(f"- {item}")

    warnings = result.get("warnings", [])
    if warnings:
        print("\nWarnings:")
        for item in warnings:
            print(f"- {item}")

    errors = result.get("errors", [])
    if errors:
        print("\nErrors:")
        for item in errors:
            print(f"- {item}")


def main() -> int:
    args = parse_args()
    result = run_smoke_checks(
        data_root=Path(args.data_root).resolve(),
        game=args.game,
        lang=args.lang,
        platform=args.platform,
        min_ram_symbols=args.min_ram_symbols,
        required_symbols=args.require_symbol,
    )
    print_result(result)

    if args.json_out:
        out = Path(args.json_out).resolve()
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")
        print(f"\nJSON report written: {out}")

    return 0 if result["ok"] else 2


if __name__ == "__main__":
    sys.exit(main())
