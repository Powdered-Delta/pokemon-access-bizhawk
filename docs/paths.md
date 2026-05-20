# Repository paths (BizHawk bundle)

Self-contained BizHawk project. ROM tables live under `data/game/`; engine code under `src/`.

## Layout

| Role | Path |
|------|------|
| EmuHawk entry | [`../pokemon.lua`](../pokemon.lua) |
| BizHawk compat | [`../compat_bizhawk.lua`](../compat_bizhawk.lua) |
| Data root resolver | [`../src/data_root.lua`](../src/data_root.lua) |
| Native engine | [`../src/main.lua`](../src/main.lua) |
| Per-game ROM tables | [`../data/game/`](../data/game/) |
| Strings (i18n) | [`../data/message/`](../data/message/) |
| WAV assets | [`../data/sounds/`](../data/sounds/) |

Removed in M1 (archived under `_trash/m1-legacy-engine/`): `data/pokemon.lua`, `data/gba.lua`, `stubs/`, upstream FFI modules.

## API notes

[bizhawk-host-api.md](bizhawk-host-api.md)

## Architecture

[architecture.md](architecture.md)

## Rom 配置

[rom-config-compatibility.md](rom-config-compatibility.md)

## ROM 参考源（工作区 temp/，只读）

[rom-reference-sources.md](rom-reference-sources.md)
