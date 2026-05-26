#!/usr/bin/env python3
"""List global calls in rse.lua that are not defined in-file (native engine risk)."""
from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RSE = ROOT / "data" / "game" / "common" / "rse.lua"

DEF_RE = re.compile(r"^function\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(")
CALL_RE = re.compile(r"\b([A-Za-z_][A-Za-z0-9_]*)\s*\(")

SKIP = {
    "if",
    "while",
    "for",
    "function",
    "return",
    "elseif",
    "end",
    "not",
    "and",
    "or",
    "type",
    "pcall",
    "pairs",
    "ipairs",
    "table",
    "string",
    "math",
    "memory",
    "bit",
    "tonumber",
    "tostring",
    "print",
    "error",
    "assert",
    "unpack",
    "format",
    "insert",
    "remove",
    "concat",
    "gsub",
    "match",
    "readbyte",
    "readword",
    "readdword",
    "readbyterange",
    "writebyte",
    "getregister",
    "rshift",
    "band",
    "bor",
}


def main() -> int:
    text = RSE.read_text(encoding="utf-8", errors="replace")
    defined = set(DEF_RE.findall(text))
    defined.update(
        {
            "PRIMARY_METATILES",
            "names",
            "maps",
            "sprites",
            "message",
            "fake_textbox",
            "tolk",
            "indicator",
        }
    )
    calls: set[str] = set()
    for line in text.splitlines():
        if line.strip().startswith("--"):
            continue
        for m in CALL_RE.finditer(line):
            name = m.group(1)
            if name not in SKIP:
                calls.add(name)

    missing = sorted(c for c in calls if c not in defined)
    boot = (ROOT / "src" / "rom_env_bootstrap.lua").read_text(encoding="utf-8", errors="replace")
    covered = [c for c in missing if f"env.{c}" in boot or f"function env.{c}" in boot]

    print(f"rse.lua: {len(defined)} defs, {len(calls)} call sites, {len(missing)} external calls")
    print("\nExternal calls NOT in rom_env_bootstrap (review):")
    for c in missing:
        if c not in covered:
            print(f"  - {c}")
    print(f"\nBootstrap covers {len(covered)}/{len(missing)} external call names")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
