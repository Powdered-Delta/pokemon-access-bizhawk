# Repository paths (BizHawk bundle)

This repo is **self-contained**: the game data pack (same root layout as nuive/pokemon-access) lives under `data/` by default; optional **`POKEMON_ACCESS_DATA_PATH`** can point to an external clone. BizHawk-only shims live next to the launcher.

## Layout

| Role | Path |
|------|------|
| EmuHawk entry | [`../pokemon.lua`](../pokemon.lua) |
| BizHawk compat | [`../compat_bizhawk.lua`](../compat_bizhawk.lua) |
| Stubs (no FFI) | [`../stubs/`](../stubs/) |
| Data root resolver | [`../src/data_root.lua`](../src/data_root.lua) |
| Main game Lua | [`../data/pokemon.lua`](../data/pokemon.lua) |
| Optional capture wrapper | [`../data/pokemon-capture.lua`](../data/pokemon-capture.lua) |
| Per-game logic | [`../data/game/`](../data/game/) |
| Strings (i18n) | [`../data/message/`](../data/message/) |
| WAV assets | [`../data/sounds/`](../data/sounds/) |

**VBA-rr:** use the canonical **pokemon-access** project and open `pokemon-access/pokemon.lua` from that tree (no `compat_bizhawk.lua`).

## API notes

[bizhawk-vba-api-map.md](bizhawk-vba-api-map.md)

## Architecture（分层与数据流）

[architecture.md](architecture.md)

## Rom 配置兼容（自研引擎）

[rom-config-compatibility.md](rom-config-compatibility.md)

## ROM 参考源（工作区，只读）

[rom-reference-sources.md](rom-reference-sources.md) · [pokeemerald-reference.md](pokeemerald-reference.md) · [pokeemerald-expansion-reference.md](pokeemerald-expansion-reference.md)

## 与同类项目的对照（中文）

[emerald-access-comparison.md](emerald-access-comparison.md)
