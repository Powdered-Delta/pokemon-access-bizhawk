#!/usr/bin/env python3
"""
Initialize a pokemon-access-style ROM pack template.
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path


CHARS_TEMPLATE = """-- Character table template
-- Fill this with the target ROM's encoding map.
"""

MEMORY_TEMPLATE = """-- Memory constants template
-- Replace addresses with target ROM values.

core_file = "rse"
"""

FONTS_TEMPLATE = """-- Fonts template (GB/GBC packs typically use this)
"""

MAPS_TEMPLATE = """-- Optional maps table
"""

SPRITES_TEMPLATE = """-- Optional sprites table
"""


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Initialize a ROM pack template.")
    parser.add_argument(
        "--data-root",
        default="data",
        help="Path to data root containing game/ (default: data).",
    )
    parser.add_argument("--game", required=True, help="Game name, e.g. emerald.")
    parser.add_argument("--lang", required=True, help="Language code, e.g. en.")
    parser.add_argument(
        "--platform",
        choices=["gba", "gb"],
        default="gba",
        help="Pack platform profile (default: gba).",
    )
    parser.add_argument(
        "--include-optional",
        action="store_true",
        help="Also create maps.lua and sprites.lua placeholders.",
    )
    parser.add_argument(
        "--force",
        action="store_true",
        help="Overwrite existing files.",
    )
    return parser.parse_args()


def write_file(path: Path, content: str, force: bool) -> str:
    if path.exists() and not force:
        return f"skip (exists): {path}"
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")
    return f"write: {path}"


def ensure_common_core(data_root: Path, force: bool) -> str:
    common_core = data_root / "game" / "common" / "rse.lua"
    if common_core.exists():
        return f"skip (exists): {common_core}"
    content = (
        "-- Common core template\n"
        "-- Replace with the actual core logic/constants used by this pack.\n"
    )
    return write_file(common_core, content, force)


def main() -> int:
    args = parse_args()
    data_root = Path(args.data_root).resolve()
    pack_dir = data_root / "game" / args.game / args.lang

    logs = []
    logs.append(write_file(pack_dir / "chars.lua", CHARS_TEMPLATE, args.force))
    logs.append(write_file(pack_dir / "memory.lua", MEMORY_TEMPLATE, args.force))

    if args.platform == "gb":
        logs.append(write_file(pack_dir / "fonts.lua", FONTS_TEMPLATE, args.force))

    if args.include_optional:
        logs.append(write_file(pack_dir / "maps.lua", MAPS_TEMPLATE, args.force))
        logs.append(write_file(pack_dir / "sprites.lua", SPRITES_TEMPLATE, args.force))

    logs.append(ensure_common_core(data_root, args.force))

    print("ROM Pack Init")
    print(f"- data_root : {data_root}")
    print(f"- game/lang : {args.game}/{args.lang}")
    print(f"- platform  : {args.platform}")
    for line in logs:
        print(f"- {line}")

    return 0


if __name__ == "__main__":
    sys.exit(main())
