#!/usr/bin/env python3
"""Scaffold a new ROM profile TOML from template."""

from __future__ import annotations

import argparse
from pathlib import Path

TEMPLATE = """# ROM profile — {title}
# SHA1 from EmuHawk: print(gameinfo.getromhash())

[meta]
schema_version = 1
platform = "{platform}"
game = "{game}"
language = "{lang}"
kind = "{kind}"
title = "{title}"

[data]
root = "data"
game = "{game}"
lang = "{lang}"

[load]
required_files = {required_files}

[ram]
# RAM_SAVEBLOCK1_POINTER = 0x3005d8c
# RAM_PLAYER_X = 0

[movement]
require_badges = true
"""


def main() -> int:
    parser = argparse.ArgumentParser(description="Create ROM profile TOML scaffold")
    parser.add_argument("--profiles-root", type=Path, default=Path("profiles"))
    parser.add_argument("--gen", default="gen3")
    parser.add_argument("--game", default="emerald")
    parser.add_argument("--kind", choices=("original", "modded"), default="modded")
    parser.add_argument("--sha1", required=True, help="40-char lowercase ROM SHA1")
    parser.add_argument("--lang", default="en")
    parser.add_argument("--platform", choices=("gba", "gb"), default="gba")
    parser.add_argument("--title", default="")
    parser.add_argument("--force", action="store_true")
    args = parser.parse_args()

    sha1 = args.sha1.lower().strip()
    if len(sha1) != 40 or not all(c in "0123456789abcdef" for c in sha1):
        raise SystemExit("error: --sha1 must be 40 hex characters")

    required = '["chars.lua", "memory.lua"]'
    if args.platform == "gb":
        required = '["chars.lua", "memory.lua", "fonts.lua"]'

    title = args.title or f"{args.game} {args.kind} {sha1[:8]}"

    out = args.profiles_root / args.gen / args.game / args.kind / f"{sha1}.toml"
    if out.exists() and not args.force:
        raise SystemExit(f"error: exists (use --force): {out}")

    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(
        TEMPLATE.format(
            platform=args.platform,
            game=args.game,
            lang=args.lang,
            kind=args.kind,
            title=title,
            required_files=required,
        ),
        encoding="utf-8",
    )
    print(f"created {out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
