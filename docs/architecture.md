# 架构说明（基于当前参考项目整理）

本文描述 **pokemon-access-bizhawk** 自包含 bundle 的分层、数据流与扩展边界，并对照 [nuive/pokemon-access](https://github.com/nuive/pokemon-access)、[TASEmulators/BizHawk](https://github.com/TASEmulators/BizHawk)、[N0N0CE/PokemonEmeraldAccess](https://github.com/N0N0CE/PokemonEmeraldAccess)（及 [介绍页](http://n0n0ce.free.fr/)）等参考来源。

---

## 0. 项目定位（与 pokemon-access 的关系）

| 说明 | 内容 |
|------|------|
| **立项** | BizHawk 优先的**独立新项目**，从头搭建兼容层、桩与工具链；不是 pokemon-access 的官方 BizHawk 移植分支。 |
| **pokemon-access 仓库** | **参考与功能对照**（地址、地图、菜单行为、多语言覆盖等），可随开发需要查阅或 diff，**不**等同于「本仓库必须长期依赖的上游产品」。 |
| **当前默认 `data/` 数据包** | **过渡期 / bootstrap**（布局与 nuive/pokemon-access 根目录一致）；可用 `POKEMON_ACCESS_DATA_PATH` 指向外部克隆；长期可替换为自研核心，启动器改为 `dofile` 自有入口即可。 |

---

## 1. 设计原则

| 原则 | 说明 |
|------|------|
| **游戏与无障碍业务** | 过渡期内在默认 **`data/`** 数据包中实现（布局与对照仓库根一致，便于 diff）；可由 **`POKEMON_ACCESS_DATA_PATH`** 挂载外部 pokemon-access；**长期目标**为自研核心，领域逻辑迁入自有树。 |
| **宿主相关的窄适配层** | BizHawk/NLua 差异（无 LuaJIT `ffi`、`memory.getregister` 等）集中在根目录 `pokemon.lua` 启动器与 `compat_bizhawk.lua`；未来自研核心时也应保持「宿主 API 不进业务深层」。 |
| **无障碍语音** | **legacy** 与 **native** 共用 [`src/socket_voice.lua`](../src/socket_voice.lua)：启动器将 **`require "tolk"`** 绑定为 **`output` / `silence`** 的薄表（无 Tolk DLL、无 HTTP/PowerShell 语音桩），经 **`comm.socketServerSendBytes`** 与 [PokemonEmeraldAccess](https://github.com/N0N0CE/PokemonEmeraldAccess) 同类协议到外置接收端；未连接时 **`console.writeline`**。 |

---

## 2. 逻辑分层（总览）

```mermaid
flowchart TB
  subgraph host["宿主：EmuHawk + NLua 5.x"]
    LUA[pokemon.lua 启动器]
    COMPAT[compat_bizhawk.lua]
    STUBS[stubs/ win-controls crc32 encoding]
    VOICE[src/socket_voice.lua]
  end

  subgraph upstream["数据包：默认 data/ 或 POKEMON_ACCESS_DATA_PATH"]
    MAIN[pokemon.lua 主循环]
    GAME[game/** 各代逻辑]
    MSG[message/**]
    SND[sounds/** WAV]
    LIB[a-star / serpent / gb / gba ...]
  end

  subgraph external["进程外（可选）"]
    RECV[Socket 接收端 参照 EmeraldAccess]
  end

  LUA --> COMPAT
  LUA --> STUBS
  LUA --> VOICE
  LUA --> MAIN
  MAIN --> GAME
  MAIN --> MSG
  MAIN --> SND
  MAIN --> LIB

  MAIN -->|tolk.output 模块名| VOICE
  VOICE -->|socketServerSendBytes| RECV
```

- **宿主层**：仅 EmuHawk 加载 `pokemon.lua`；负责路径解析、`package.preload`（含 **`tolk` → socket_voice**）、`package.loadlib` hook、`bit` 与 `unpack`/`math.pow` 等环境修补，然后按 **`POKEMON_ACCESS_ENGINE`** 选择 `dofile` 入口。  
- **兼容层**：`compat_bizhawk.lua` 在检测到 BizHawk API（`event` / `emu` 等）且缺少 `memory.getregister` 时注入 VBA 风格别名，并固定 **System Bus** 域（与 EmeraldAccess 在入口 `memory.usememorydomain("System Bus")` 的思路一致）。  
- **桩模块层**：`stubs/` 拦截 **`win-controls`、`crc32`、`encoding`**，避免加载数据包内同名 FFI 实现；**不**再提供 `stubs/tolk.lua`。  
- **游戏层**：数据根目录（默认 `data/`）下的引擎与 `game/` 等；行为以对照仓库为准；BizHawk 上通过兼容层满足其对 `memory` / `emu` / `event` 的调用习惯。

---

## 3. 启动序列（时序）

```mermaid
sequenceDiagram
  participant EH as EmuHawk
  participant L as pokemon.lua
  participant C as compat_bizhawk.lua
  participant R as src/data_root.lua
  participant U as DATA_ROOT/pokemon.lua

  EH->>L: loadfile / dofile（须来自磁盘路径）
  L->>L: 解析 this_dir、设置 package.path / preload / loadlib hook
  L->>R: 解析 POKEMON_ACCESS_DATA_ROOT
  L->>C: loadfile + 执行
  C->>C: usememorydomain System Bus、注册 memory.* 别名与 event 钩子映射
  L->>L: 替换 bit、unpack、math.pow
  L->>U: dofile(DATA_ROOT/pokemon.lua)
  U->>U: require a-star / message / …（桩优先）
  U-->>EH: 主循环 while + emu.frameadvance 等
```

若从控制台粘贴脚本导致无路径，启动器依赖 **`POKEMON_ACCESS_BIZHAWK_ROOT`** 或 cwd 探测；这与「必须把脚本放在 BizHawk 安装树旁」的发布方式（参考 EmeraldAccess 的 bat 固定工作目录）是同一类工程问题。

---

## 4. 数据平面

### 4.1 内存与总线

| 层级 | 职责 |
|------|------|
| BizHawk `memory` / `emu` | 实际读写字节、寄存器；域由核心暴露（mGBA 常用 **System Bus**）。 |
| `compat_bizhawk.lua` | `memory.readword` → `read_u16_le`、`getregister` → `emu.getregister`、`registerexec` → `event.on_bus_exec` 等。 |
| 数据包内 `*.lua` | 仍写 VBA 风格地址与 API 名；不感知 BizHawk 域名字符串细节。 |

对照 **PokemonEmeraldAccess** 的 [`Memory.lua`](https://github.com/N0N0CE/PokemonEmeraldAccess)：对方在 Lua 内再包一层按地址高位选 **EWRAM / ROM** 等域；本仓库把「与 VBA 对齐」放在 **compat**，上游保持扁平地址为主，复杂域差异在 [bizhawk-vba-api-map.md](bizhawk-vba-api-map.md) 中逐项说明。

### 4.2 输入与音频

- **输入**：上游使用 `input.read()` 等；compat 可转发到 `input.get()`（键名映射仍为后续工作，对照 EmeraldAccess 与 BizHawk 键名差异文档）。  
- **音频**：`package.loadlib` 对 `audio.dll` 返回空表，避免缺 DLL 崩溃；与 EmeraldAccess「音效走外置控制器」不同，当前不强制外置音效管道。

---

## 5. 语音 / 读屏平面

```mermaid
flowchart LR
  subgraph game["游戏脚本 legacy 或 native"]
    CALL[tolk.output / silence]
  end

  subgraph impl["src/socket_voice.lua"]
    ENC[lua_string_to_data_string 命令字节 2]
    SOCK[comm.socketServerSendBytes]
    CONS[console.writeline]
  end

  subgraph ext["外置进程（自备）"]
    RECV[与 EmeraldAccess 兼容的接收端]
  end

  CALL --> ENC
  ENC --> SOCK
  ENC --> CONS
  SOCK --> RECV
```

| 说明 | 内容 |
|------|------|
| **EmuHawk 启动** | 使用 **`--socket_ip` / `--socket_port`** 以便 `comm.socketServerSendBytes` 有对端。 |
| **调试** | `POKEMON_ACCESS_VOICE_DEBUG = true` 时打印 socket 是否已连接。 |
| **与 EmeraldAccess** | 字节编码与命令前缀与对方 `voice_string` 思路对齐；具体接收端实现见对方仓库。 |

---

## 6. 与参考项目架构对照（简表）

| 维度 | nuive/pokemon-access | PokemonEmeraldAccess | 本仓库 |
|------|----------------------|----------------------|--------|
| 游戏范围 | 多代、多语言表 | 以绿宝石为中心 | **独立新作**；默认 `data/` 全树便于对照，或 `POKEMON_ACCESS_DATA_PATH` 指外部；长期可换自研核心 |
| 宿主 | VBA-rr | BizHawk + bat 启动控制器 | BizHawk |
| FFI / Tolk | 宿主 DLL + LuaJIT ffi | 无（语音外置） | **`tolk` 不重载为 ffi**；`win-controls` 等用 `stubs/` 屏蔽数据包内 ffi |
| 语音通道 | Tolk 等 | Socket + exe + NVDA | **`tolk` 名绑定** → `socket_voice` → Socket（无 Tolk 产品） |
| 内存抽象 | VBA memory API | 自封装 Memory + 多域 | compat 映射到 BizHawk |

更细的异同见 [emerald-access-comparison.md](emerald-access-comparison.md)。

---

## 7. 目录与架构层映射

| 路径 | 架构层 |
|------|--------|
| `pokemon.lua` | 启动 / 环境 / 安全加载顺序 |
| `compat_bizhawk.lua` | 宿主 API 适配（内存、事件、可选输入） |
| `stubs/` | `win-controls`、`crc32`、`encoding`（无 FFI） |
| `data/` | 领域数据与过渡期引擎（与对照仓库根布局一致；可外部覆盖） |
| `src/` | `data_root.lua`、`socket_voice.lua`、`main.lua`（native）等 |
| `docs/` | 架构、API 映射、路径、对照说明 |

---

## 8. 扩展点与已知边界

**便于扩展**

- 新语音后端：替换或扩展 `src/socket_voice.lua` 的编码/发送逻辑，或改 `package.preload["tolk"]` 的返回值（保持 `output` 签名与上游脚本兼容即可）。  
- 单游戏强化（如绿宝石）：可在 **不修改** 默认 bundle 的前提下，用 `POKEMON_ACCESS_DATA_PATH` 指向 fork；或在 `data/game/emerald` 等子树中迭代。  
- 键位映射：集中在 compat 或独立 `input_compat.lua`（尚未单独拆文件）。

**已知边界**

- 主循环仍以 `emu.frameadvance()` 为主；未采用 EmeraldAccess 中 **`emu.yield()`** 减轻负载的策略（见对照文档）。  
- **P 键寻路** 仅播报，不注入 `joypad`（与上游一致）。  
- 未启动外置接收端时仅有控制台输出，无本机自动 TTS。

---

## 9. 相关文档

- [rom-config-compatibility.md](rom-config-compatibility.md) — 自研引擎与 pokemon-access 风格 **Rom 包** 的兼容策略  
- [bizhawk-vba-api-map.md](bizhawk-vba-api-map.md) — API 级对照表  
- [paths.md](paths.md) — 仓库内路径  
- [emerald-access-comparison.md](emerald-access-comparison.md) — 与 PokemonEmeraldAccess 的对照  
