#!/usr/bin/env python3
"""
Validate pokemon-access-style ROM pack layout for pokemon-access-bizhawk.

This tool is intended for human operators (sighted workflow) and CI checks.
It verifies required files, core chain references, and optional pack files.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import List, Optional


CORE_FILE_PATTERNS = [
    re.compile(r'core_file\s*=\s*"([^"]+)"'),
    re.compile(r"core_file\s*=\s*'([^']+)'"),
]


@dataclass
class ValidationReport:
    ok: bool = True
    data_root: str = ""
    game: str = ""
    language: str = ""
    platform: str = ""
    required_files: List[str] = field(default_factory=list)
    missing_files: List[str] = field(default_factory=list)
    warnings: List[str] = field(default_factory=list)
    core_file: Optional[str] = None
    checked_files: List[str] = field(default_factory=list)

    def mark_missing(self, path: Path) -> None:
        self.ok = False
        self.missing_files.append(str(path))

    def add_checked(self, path: Path) -> None:
        self.checked_files.append(str(path))


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Validate ROM pack layout and loading chain."
    )
    parser.add_argument(
        "--data-root",
        default="data",
        help="Path to data root containing pokemon.lua and game/ (default: data).",
    )
    parser.add_argument("--game", required=True, help="Game pack name, e.g. emerald.")
    parser.add_argument(
        "--lang", required=True, help="Language pack name, e.g. en, es, pt-br."
    )
    parser.add_argument(
        "--platform",
        choices=["gba", "gb"],
        default="gba",
        help="Pack platform profile; controls required base files (default: gba).",
    )
    parser.add_argument(
        "--json-out",
        help="Optional path to write a JSON report.",
    )
    return parser.parse_args()


def required_files_for_platform(platform: str) -> List[str]:
    if platform == "gb":
        return ["chars.lua", "memory.lua", "fonts.lua"]
    return ["chars.lua", "memory.lua"]


def read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8", errors="replace")


def detect_core_file(source_text: str) -> Optional[str]:
    for pattern in CORE_FILE_PATTERNS:
        match = pattern.search(source_text)
        if match:
            return match.group(1).strip()
    return None


def validate_pack(
    data_root: Path,
    game: str,
    lang: str,
    platform: str,
) -> ValidationReport:
    report = ValidationReport(
        data_root=str(data_root),
        game=game,
        language=lang,
        platform=platform,
    )

    pokemon_lua = data_root / "pokemon.lua"
    if not pokemon_lua.exists():
        report.mark_missing(pokemon_lua)
        report.warnings.append("data_root is missing pokemon.lua; loader fallback may fail.")
    else:
        report.add_checked(pokemon_lua)

    base = data_root / "game" / game / lang
    if not base.exists():
        report.mark_missing(base)
        report.warnings.append("game/language directory does not exist.")
        return report
    report.add_checked(base)

    required = required_files_for_platform(platform)
    report.required_files = list(required)

    required_texts = {}
    for name in required:
        file_path = base / name
        if not file_path.exists():
            report.mark_missing(file_path)
            continue
        report.add_checked(file_path)
        required_texts[name] = read_text(file_path)

    if "memory.lua" in required_texts:
        core_file = detect_core_file(required_texts["memory.lua"])
        report.core_file = core_file
        if not core_file:
            report.ok = False
            report.warnings.append(
                "memory.lua does not expose core_file assignment; rom_pack_loader will fail."
            )
        else:
            common_file = data_root / "game" / "common" / f"{core_file}.lua"
            if not common_file.exists():
                report.mark_missing(common_file)
            else:
                report.add_checked(common_file)

    # Optional files loaded conditionally by rom_pack_loader.
    for optional_name in ["maps.lua", "sprites.lua", "core.lua"]:
        optional_file = base / optional_name
        if optional_file.exists():
            report.add_checked(optional_file)
        else:
            report.warnings.append(f"optional file missing: {optional_file}")

    game_main = data_root / "game" / game / "main.lua"
    if game_main.exists():
        report.add_checked(game_main)
    else:
        report.warnings.append(f"optional file missing: {game_main}")

    return report


def print_human_report(report: ValidationReport) -> None:
    print("ROM Pack Validation")
    print(f"- data_root : {report.data_root}")
    print(f"- game/lang : {report.game}/{report.language}")
    print(f"- platform  : {report.platform}")
    print(f"- status    : {'PASS' if report.ok else 'FAIL'}")
    if report.core_file:
        print(f"- core_file : {report.core_file}")
    print(f"- required  : {', '.join(report.required_files)}")

    if report.missing_files:
        print("\nMissing files:")
        for item in report.missing_files:
            print(f"- {item}")

    if report.warnings:
        print("\nWarnings:")
        for item in report.warnings:
            print(f"- {item}")

    print(f"\nChecked items: {len(report.checked_files)}")


def main() -> int:
    args = parse_args()
    report = validate_pack(
        data_root=Path(args.data_root).resolve(),
        game=args.game,
        lang=args.lang,
        platform=args.platform,
    )

    print_human_report(report)

    if args.json_out:
        json_path = Path(args.json_out).resolve()
        json_path.parent.mkdir(parents=True, exist_ok=True)
        json_path.write_text(
            json.dumps(report.__dict__, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )
        print(f"\nJSON report written: {json_path}")

    return 0 if report.ok else 2


if __name__ == "__main__":
    sys.exit(main())
