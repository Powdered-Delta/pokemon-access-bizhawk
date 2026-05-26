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

## 本地 BizHawk 参考（工作区）

开发与排错时可直接查源码，**不要**把 BizHawk 仓库编进本 bundle 运行时依赖。

| 路径 | 内容 |
|------|------|
| `../BizHawk/` | [TASEmulators/BizHawk](https://github.com/TASEmulators/BizHawk) 源码（与 2.11 接近） |
| `../BizHawk-2.11-win-x64/` | 你本机 **2.11 发行版**（`EmuHawk.exe`、自带 `Lua/` 示例脚本） |

### 常用源码入口（Lua / GBA）

| 主题 | 相对 `BizHawk/` 的路径 |
|------|-------------------------|
| `input.get` 键名、示例 | `Assets/Lua/_docs_luacats/input.d.lua`、`src/BizHawk.Client.Common/lua/CommonLibs/InputLuaLibrary.cs` |
| `joypad.set` 重载 | `src/BizHawk.Client.Common/lua/CommonLibs/JoypadLuaLibrary.cs` |
| `comm.socketServerSendBytes` | `src/BizHawk.Client.Common/lua/CommonLibs/CommLuaLibrary.cs`、`Assets/Lua/_docs_luacats/comm.d.lua` |
| 内存域 / `read_u16_le` | `src/BizHawk.Client.Common/lua/CommonLibs/MemoryLuaLibrary.cs` |
| `gameinfo.getromhash` | `src/BizHawk.Client.Common/lua/CommonLibs/GameInfoLuaLibrary.cs` |
| GBA 核心（非 Lua） | `src/BizHawk.Emulation.Cores/Consoles/Nintendo/GBA/` 等 |

说明：`input.get()` 返回的键名多为 **首字母大写**（如 `"Shift"`、`"K"`），本仓库 `src/input_keys.lua` 会转成小写再匹配。

### 与自动行走冲突的默认热键

BizHawk 默认（见 `BizHawk/src/BizHawk.Client.Common/config/Binding.cs`）：

| 键 | 功能 |
|----|------|
| F1–F10 | 读档槽 1–10 |
| Shift+F1–F10 | 存档槽 1–10 |

本仓库自动行走默认 **G**，避免占用 F6（读档槽 6）。

发行版自带脚本示例：`BizHawk-2.11-win-x64/Lua/GBA/`、`Input_Display.lua`（鼠标/键位显示）。

## 历史文档

VBA-rr 对照表已移至 `_trash/docs/bizhawk-vba-api-map.md`（仅作考古参考，不再维护）。
