# 与 PokemonEmeraldAccess 的对照说明（参照用）

本文档说明本仓库（**pokemon-access-bizhawk** + 默认 **`data/`** 数据包，或 **`POKEMON_ACCESS_DATA_PATH`** 外部布局）与 **PokemonEmeraldAccess** 在目标与实现上的异同，便于借鉴思路而非逐行合并代码。

## 参考来源

| 项目 | 链接 | 说明 |
|------|------|------|
| PokemonEmeraldAccess | [github.com/N0N0CE/PokemonEmeraldAccess](https://github.com/N0N0CE/PokemonEmeraldAccess) | BizHawk 下《宝可梦 绿宝石》无障碍脚本；Lua + 外置 C++ 声音控制器 + NVDA |
| 作者介绍页 | [n0n0ce.free.fr](http://n0n0ce.free.fr/) | 需求说明、快捷键（Y/T/L/K 等）、已知问题与版本历史 |

## 目标与范围

| 维度 | PokemonEmeraldAccess | 本仓库 |
|------|----------------------|--------|
| 游戏 | 以 **绿宝石** 为主，深度定制 RAM/菜单/战斗朗读 | **多代际** 脚本树（默认 `data/game/*`），布局与 nuive/pokemon-access 对照 |
| 宿主 | BizHawk / EmuHawk（作者文档针对 2.8） | BizHawk + mGBA 等；以 **Lua 5.4 / NLua** 为约束做兼容层 |
| 读屏/语音 | **不**在 Lua 内用 Tolk；通过 **`comm.socketServerSendBytes`** 把编码后的字节发给 **外置 exe**，由控制器驱动 **NVDA** | **`package.preload`** 替换 `tolk` 等 FFI 模块；语音可走 **HTTP + curl**（如本地 Piper 服务）或可选 PowerShell SAPI |

## 实现上可对齐的点

1. **内存域**  
   PokemonEmeraldAccess 在入口调用 `memory.usememorydomain("System Bus")`，并在自封装 `Memory.read` 里按地址高位选择 **EWRAM / IWRAM / ROM** 等域再调用 `memory.read_u8` / `read_u16_le` 等。与本仓库 `compat_bizhawk.lua`「System Bus + VBA 风格 API 映射」目标一致，可用于核对边界行为（例如显式 **ROM** 域读取）。

2. **「重」能力外置**  
   对方用 **Socket + 独立进程** 承担朗读与音效协议；本仓库用 **小 HTTP 服务**（`scripts/piper_tts_server.py`）承担离线 TTS。抽象相同：**Lua 只发短命令，复杂能力在进程外**。

3. **主循环与帧**  
   对方脚本在部分分支使用 **`emu.yield()`**（非暂停时）以减轻每帧 `emu.frameadvance()` 的体感延迟。若本仓库后续优化「按键/播报响应」，可做对照实验，再决定是否引入类似模式（需注意与现有 `while true` 循环的兼容性）。

4. **事件钩子**  
   对方大量使用 `event.onmemorywrite` 等监听绿宝石固定地址（例如文本相关 RAM）。本仓库若针对 **单游戏**（如绿宝石）做增强，可参考其**地址与状态机**思路，但常量与流程应单独维护，避免与通用 `pokemon-access` 逻辑强行耦合。

## 不建议直接做的

- **整仓库合并**：许可证、维护边界、单游戏 vs 多游戏架构均不同；宜「对照文档 + 按需抄思路」。
- **照搬 Socket 协议**：需同时维护 C++ 控制器与 NVDA 环境；若需要 NVDA 级体验，应单独立项评估，而不是替换当前 HTTP TTS 路径的唯一方案。

## 相关本仓库文档

- [architecture.md](architecture.md) — 整体架构（含与本对照的衔接）  
- [bizhawk-vba-api-map.md](bizhawk-vba-api-map.md) — VBA-rr Lua 与 BizHawk API 对应关系  
- [paths.md](paths.md) — 本 bundle 内路径说明  
