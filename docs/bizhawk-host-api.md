# BizHawk 宿主 API 与 compat 层

本仓库仅在 EmuHawk 下运行。与 ROM 数据表相关的内存读写在 [`compat_bizhawk.lua`](../compat_bizhawk.lua) 中提供统一别名（例如 `memory.readword` → `memory.read_u16_le`），并固定 **System Bus** 域。

## 启动顺序

1. [`pokemon.lua`](../pokemon.lua) — 解析路径、注册 `package.preload["tolk"]` → [`src/socket_voice.lua`](../src/socket_voice.lua)
2. [`compat_bizhawk.lua`](../compat_bizhawk.lua) — 内存 / 事件 / `emu.platform` 补丁
3. [`src/data_root.lua`](../src/data_root.lua) — 解析 `data/` 或 `POKEMON_ACCESS_DATA_PATH`
4. [`src/main.lua`](../src/main.lua) — 原生引擎主循环

## 语音

- 不使用 Tolk DLL；`tolk.output` 为模块名兼容，实际走 `comm.socketServerSendBytes`（需 `--socket_ip` / `--socket_port`）。
- 外置接收端协议与 [PokemonEmeraldAccess](https://github.com/N0N0CE/PokemonEmeraldAccess) 对齐。

## 输入

- 使用 BizHawk `input.get()`；键名归一化在 `src/` 各模块内处理（见后续 `src/input.lua`）。

## 历史文档

VBA-rr 对照表已移至 `_trash/docs/bizhawk-vba-api-map.md`（仅作考古参考，不再维护）。
