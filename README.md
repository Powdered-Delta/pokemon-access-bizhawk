# BizHawk 无障碍脚本（自包含 bundle）

## 项目定位

这里从立项上就是 **BizHawk / NLua 优先的新项目**：自己搭目录、兼容层与语音管线，而不是「给 VBA 版 [pokemon-access](https://github.com/nuive/pokemon-access) 做官方适配层」。  
[nuive/pokemon-access](https://github.com/nuive/pokemon-access) 的角色是 **功能与行为对照、地址与表逻辑的参考**；本仓库可以逐步用自研模块替换默认数据包，对照仓库不必成为运行时依赖。

**当前状态：**默认数据包在 [`data/`](data/) 目录（与上游 **pokemon-access** 仓库根布局一致：`pokemon.lua`、`game/`、`message/`、`sounds/` 等），便于快速跑通与逐项对照；这是 **bootstrap / 过渡期** 安排。也可用环境变量或全局 **`POKEMON_ACCESS_DATA_PATH`** 指向 **任意** 兼容布局的目录（例如本机克隆的 pokemon-access），无需把该克隆拷进本仓库。

---

本 bundle **可独立克隆使用**：游戏 Lua 与资源默认在 `data/`。若要与对照仓库 diff，可同步更新 `data/` 或仅通过 `POKEMON_ACCESS_DATA_PATH` 指向上游克隆。

## 在 EmuHawk 里打开什么

**Lua 脚本：** 仓库根目录的 [`pokemon.lua`](pokemon.lua)。

**务必**使用 **文件 → 打开脚本**，在磁盘上选中本文件。若把脚本粘贴进控制台，Lua 会认为来源是 `[string "main"]`（无路径），启动器会退回到从 EmuHawk **当前工作目录**（常见为 `…\BizHawk-2.11-win-x64\`）向上探测 `..\pokemon-access-bizhawk\`。若目录布局不同，可在运行前设置：

`POKEMON_ACCESS_BIZHAWK_ROOT = [[D:\你的路径\pokemon-access-bizhawk]]`（末尾可有可无 `\`）。

## 启动器做了什么

1. 为 **`tolk`、`win-controls`、`crc32`、`encoding`** 注册 **`package.preload`**，从旁路 [`stubs/`](stubs/) 用 `loadfile` 加载（EmuHawk 的 cwd 往往不是脚本目录，仅靠 `package.path` 仍可能加载到上游 FFI 文件，preload 可避免）。并 hook **`package.loadlib`**，对 `audio.dll` / `luaopen_audio` 提供空实现，避免依赖本机 DLL。
2. 执行 [`compat_bizhawk.lua`](compat_bizhawk.lua)，映射 VBA 风格的 `memory.getregister`、`memory.registerexec` 等。
3. 用一小段 Lua 5.4 实现覆盖全局 **`bit`**，避免 EmuHawk 内置 `bit.*` 每帧刷弃用警告。
4. 通过 [`src/data_root.lua`](src/data_root.lua) 解析 **`POKEMON_ACCESS_DATA_ROOT`**（默认 `./data/`，可被 `POKEMON_ACCESS_DATA_PATH` 覆盖为外部 pokemon-access 布局），设置 `package.path` 后 **`dofile`** 该目录下的 [`pokemon.lua`](data/pokemon.lua)。

Lua 5.4 等可移植修补（例如 `require "a-star"`）在数据包目录（默认 `data/`）中。

## 目录说明

| 路径 | 作用 |
|------|------|
| `pokemon.lua` | EmuHawk 入口 |
| `compat_bizhawk.lua` | 宿主相关 API 兼容 |
| `stubs/*.lua` | 纯 Lua 的 `tolk`、`win-controls`、`crc32`、`encoding`（无 FFI） |
| `stubs/tolk.lua`（Windows） | **默认：**若设置全局或环境变量 `POKEMON_ACCESS_TTS_URL`，则把每句输出以 `payload=<url编码>` 形式 **POST** 到该 URL（`start /B` + **`%SystemRoot%\System32\curl.exe`**，不阻塞游戏循环）。需自备接受该表单的本地 TTS 服务（字段名与 BizHawk `comm.httpPost` 一致）。可选：`POKEMON_ACCESS_TTS_USE_COMM = true` 时先尝试 `comm.httpPost`（会阻塞；且需用 `--url-post`/`--url-get` 等方式启用 EmuHawk 的 HTTP）。**旧版：**`POKEMON_ACCESS_SPEECH_POWERSHELL = true` 恢复 PowerShell + System.Speech。`POKEMON_ACCESS_SPEECH = false` 关闭所有语音后端（仅控制台）。`POKEMON_ACCESS_SPEECH_DEBUG = true` 打印启动命令等调试信息。 |
| `data/` | 默认游戏数据包（与 nuive/pokemon-access 根目录布局一致）；可由 `POKEMON_ACCESS_DATA_PATH` 改为外部路径 |
| `src/` | BizHawk 侧迁出逻辑（当前含 [`data_root.lua`](src/data_root.lua)） |
| `docs/` | 说明文档（见下） |
| `scripts/piper_tts_server.py` | 可选：离线 Piper 的本地 HTTP 小服务 |

### 原生引擎（无 Tolk，Socket 播报，对齐 PokemonEmeraldAccess）

设置 **`POKEMON_ACCESS_ENGINE=native`**（全局或环境变量）时：

- **不**加载 `data/pokemon.lua`，改跑 [`src/main.lua`](src/main.lua)；
- **不**注册 Tolk HTTP/PowerShell 桩，语音走 **`comm.socketServerSendBytes`**（与 [PokemonEmeraldAccess](https://github.com/N0N0CE/PokemonEmeraldAccess) 相同思路），需用例如 **`--socket_ip=127.0.0.1 --socket_port=12345`** 启动 EmuHawk，并运行兼容的外部接收端；详见 [`src/README.md`](src/README.md) 与 [`src/socket_voice.lua`](src/socket_voice.lua)。

默认仍为 **`legacy`**（走 `data/pokemon.lua` + `stubs/tolk` 等）。

### 数据路径（外部 pokemon-access 克隆）

在运行前设置全局或环境变量（路径下须存在 **`pokemon.lua`**）：

`POKEMON_ACCESS_DATA_PATH = [[D:\repos\pokemon-access]]`

无效或缺失时使用 bundle 内 **`data/`**。详见 [`src/README.md`](src/README.md)。

### 文档索引

- [docs/rom-config-compatibility.md](docs/rom-config-compatibility.md) — **Rom 配置兼容**：自研引擎 + 上游 `game/` 布局、加载顺序、与「操作逻辑一致」的关系  
- [docs/architecture.md](docs/architecture.md) — **架构**：分层、数据流、语音平面、与参考项目对照  
- [docs/bizhawk-vba-api-map.md](docs/bizhawk-vba-api-map.md) — VBA-rr ↔ BizHawk API 对照  
- [docs/paths.md](docs/paths.md) — 本仓库内路径  
- [docs/emerald-access-comparison.md](docs/emerald-access-comparison.md) — 与 **PokemonEmeraldAccess** 的对照（参照用）

## 离线 TTS（Piper）

1. 从 [rhasspy/piper releases](https://github.com/rhasspy/piper/releases) 下载 Windows 版 **Piper**，解压出 `piper.exe` 及同目录 DLL。  
2. 从 [rhasspy/piper-voices](https://huggingface.co/rhasspy/piper-voices) 下载语音模型（`.onnx` 与同目录 `.onnx.json`，中文可看 `zh/zh_CN` 等）。  
3. 启动辅助脚本（仅 Python 标准库）：

   `python scripts\piper_tts_server.py --piper D:\路径\piper.exe --model D:\路径\zh_CN-huayan-medium.onnx --host 127.0.0.1 --port 8787`

   或通过环境变量：`PIPER_EXE`、`PIPER_MODEL`，以及可选的 `PIPER_TTS_HOST` / `PIPER_TTS_PORT`。

4. 在 Lua 里（在脚本消费 `tolk` 之前）设置：

   `POKEMON_ACCESS_TTS_URL = "http://127.0.0.1:8787/speak"`

`GET /health` 返回纯文本 `piper-tts ok` 便于自检。服务端对请求加锁串行化，避免多句语音叠在一起。

## 后续想法

### 自动行走（Auto-walk）

当前 **P** 路点寻路只**朗读**步骤（`speak_path` → `tolk.output`），**不会**代按方向键；VBA 上游同样没有 `joypad` 驱动角色移动。

**可能方向：**可选的 BizHawk 专用模式，通过 **`joypad.set`** 按帧/短 burst 注入输入并 `emu.frameadvance()`，并对菜单、战斗、对话框与用户中断加保护，用开关（例如 `POKEMON_ACCESS_AUTO_WALK` 或单独热键）控制，默认仍为「只播报、不代操作」，以保持与 VBA 侧体验一致。

---

## 致谢与参考

开发与对照中参考或依赖了以下公开项目与资源（排名不分先后）：

| 名称 | 链接 | 说明 |
|------|------|------|
| **pokemon-access** | [github.com/nuive/pokemon-access](https://github.com/nuive/pokemon-access) | **功能与行为对照**、地址与表逻辑参考；可通过 `POKEMON_ACCESS_DATA_PATH` 挂载其克隆；bundle 内默认 `data/` 便于 diff，**非**本项目的长期产品定义 |
| **BizHawk / EmuHawk** | [github.com/TASEmulators/BizHawk](https://github.com/TASEmulators/BizHawk) | 模拟器与 Lua API 宿主；`compat_bizhawk` 与文档中的 API 说明均针对其 Lua 环境 |
| **PokemonEmeraldAccess** | [github.com/N0N0CE/PokemonEmeraldAccess](https://github.com/N0N0CE/PokemonEmeraldAccess) | BizHawk 下绿宝石无障碍的同类实践；[作者介绍页](http://n0n0ce.free.fr/) 说明了需求与快捷键；与本项目的对照见 [docs/emerald-access-comparison.md](docs/emerald-access-comparison.md) |
| **Piper** | [github.com/rhasspy/piper](https://github.com/rhasspy/piper) | 离线神经 TTS 引擎 |
| **piper-voices** | [huggingface.co/rhasspy/piper-voices](https://huggingface.co/rhasspy/piper-voices) | Piper 语音模型集合 |

以上项目各自保留原许可证与版权声明。对照仓库用于核对行为时以其为准；本仓库自研部分以本仓库实现与文档为准。
