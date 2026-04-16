# Repository paths (BizHawk bundle)

This repo is **self-contained**: the VBA-rr–oriented game tree is vendored under `pokemon-access/`, next to the EmuHawk launcher and BizHawk-only shims.

## Layout

| Role | Path |
|------|------|
| EmuHawk entry | [`../pokemon.lua`](../pokemon.lua) |
| BizHawk compat | [`../compat_bizhawk.lua`](../compat_bizhawk.lua) |
| Stubs (no FFI) | [`../stubs/`](../stubs/) |
| Main game Lua | [`../pokemon-access/pokemon.lua`](../pokemon-access/pokemon.lua) |
| Optional capture wrapper | [`../pokemon-access/pokemon-capture.lua`](../pokemon-access/pokemon-capture.lua) |
| Per-game logic | [`../pokemon-access/game/`](../pokemon-access/game/) |
| Strings (i18n) | [`../pokemon-access/message/`](../pokemon-access/message/) |
| WAV assets | [`../pokemon-access/sounds/`](../pokemon-access/sounds/) |

**VBA-rr:** use the canonical **pokemon-access** project and open `pokemon-access/pokemon.lua` from that tree (no `compat_bizhawk.lua`).

## API notes

[bizhawk-vba-api-map.md](bizhawk-vba-api-map.md)

## Architecture（分层与数据流）

[architecture.md](architecture.md)

## 与同类项目的对照（中文）

[emerald-access-comparison.md](emerald-access-comparison.md)
