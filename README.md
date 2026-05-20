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

1. **`require "tolk"`** 不再加载任何 Tolk DLL / HTTP / PowerShell 兼容层：由 [`src/socket_voice.lua`](src/socket_voice.lua) 提供 **`output` / `silence`**，与 [PokemonEmeraldAccess](https://github.com/N0N0CE/PokemonEmeraldAccess) 一样走 **`comm.socketServerSendBytes`**（需 **`--socket_ip` / `--socket_port`**），未连上 socket 时仅 **`console.writeline`**。  
2. 为 **`win-controls`、`crc32`、`encoding`** 注册 **`package.preload`**，从 [`stubs/`](stubs/) 加载（避免数据包内 FFI 同名模块）。并 hook **`package.loadlib`**，对 `audio.dll` / `luaopen_audio` 提供空实现。  
3. 执行 [`compat_bizhawk.lua`](compat_bizhawk.lua)，映射 VBA 风格的 `memory.getregister`、`memory.registerexec` 等。  
4. 用 Lua 5.4 实现覆盖全局 **`bit`**，并补齐 **`unpack` / `math.pow`**。  
5. 通过 [`src/data_root.lua`](src/data_root.lua) 解析 **`POKEMON_ACCESS_DATA_ROOT`**，设置 `package.path` 后按模式加载主脚本（见下）。

**调试语音：** `POKEMON_ACCESS_VOICE_DEBUG = true` 时多打一行 socket 是否已连接。

## 运行模式

| 模式 | 设置 | 行为 |
|------|------|------|
| **native**（默认） | 不设或 `POKEMON_ACCESS_ENGINE=native` | `dofile(src/main.lua)`，自研骨架 + 同一套 `socket_voice`。 |
| **legacy**（调试/迁移） | 显式设置 `POKEMON_ACCESS_ENGINE=legacy` | `dofile(data/pokemon.lua)`；播报仍经 **`tolk` 模块名** → `socket_voice`（无 Tolk 产品）。 |

两种模式语音协议相同；均需外置 socket 接收端才能朗读（与 EmeraldAccess 架构一致）。

### native 自动行走（M3 初版）

- 热键：`P` 启动/取消自动行走，`O` 播报状态，`ESC` 强制停止；
- 目标坐标：通过 `POKEMON_ACCESS_NATIVE_OPTS.autowalk.target = {x=..., y=...}` 配置，或 `POKEMON_ACCESS_AUTO_WALK_TARGET=x,y`；
- 内置安全：网格路径规划（BFS）、卡住/偏离路径重规划、重规划次数上限、默认地图切换自动停止。
- 秘传技能/移动能力：`surf`、`dive`、`waterfall`、`whirlpool`、`cut` 需显式启用；规划器会结合徽章条件判断能否通行。

示例：

`POKEMON_ACCESS_NATIVE_OPTS = { game="emerald", data="en", required_files={"chars.lua","memory.lua"}, autowalk={ target={x=10,y=8}, capabilities={surf=true,dive=false,waterfall=false}, start_key="P", status_key="O", stuck_threshold=20, max_replans=4, allow_map_change=false } }`

## 目录说明

| 路径 | 作用 |
|------|------|
| `pokemon.lua` | EmuHawk 入口 |
| `compat_bizhawk.lua` | 宿主相关 API 兼容 |
| `stubs/*.lua` | `win-controls`、`crc32`、`encoding`（无 FFI） |
| `src/socket_voice.lua` | 播报：`console` + `comm.socketServerSendBytes`（无 Tolk / 无 HTTP） |
| `data/` | 默认游戏数据包；可由 `POKEMON_ACCESS_DATA_PATH` 指向外部 |
| `src/` | `data_root.lua`、`rom_pack_loader.lua`、`main.lua`（native）等 |
| `docs/` | 说明文档 |

### 数据路径（外部 pokemon-access 克隆）

`POKEMON_ACCESS_DATA_PATH = [[D:\repos\pokemon-access]]`（须含 `pokemon.lua`）。无效则使用 bundle 内 **`data/`**。详见 [`src/README.md`](src/README.md)。

### 文档索引

- [docs/development-rules.md](docs/development-rules.md) — 开发规范：参考边界、目标能力、当前偏差与里程碑验收  
- [docs/rom-reference-sources.md](docs/rom-reference-sources.md) — ROM 参考源总览（pret / Expansion 双轨）  
- [docs/pokeemerald-reference.md](docs/pokeemerald-reference.md) — pret 绿宝石反编译参考摘要  
- [docs/pokeemerald-expansion-reference.md](docs/pokeemerald-expansion-reference.md) — RHH Expansion 改版模板参考摘要  
- [docs/rom-config-compatibility.md](docs/rom-config-compatibility.md) — Rom 配置兼容与自研引擎  
- [docs/architecture.md](docs/architecture.md) — 架构与数据流  
- [docs/bizhawk-vba-api-map.md](docs/bizhawk-vba-api-map.md) — VBA-rr ↔ BizHawk API 对照  
- [docs/paths.md](docs/paths.md) — 仓库内路径  
- [docs/emerald-access-comparison.md](docs/emerald-access-comparison.md) — 与 PokemonEmeraldAccess 对照  

### ROM 适配工具链（M2）

1) 初始化模板（新语言包/魔改分支起步）：

`python tools\rom_pack_init.py --data-root data --game emerald --lang zh-cn --platform gba --include-optional`

2) 结构校验（面向明眼用户/CI）：

`python tools\rom_pack_validate.py --data-root data --game emerald --lang en --platform gba`

3) 最小回归（内容烟测）：

`python tools\rom_pack_smoke_test.py --data-root data --game emerald --lang en --platform gba --require-symbol RAM_PLAYER_X --require-symbol RAM_PLAYER_Y`

可选输出 JSON 报告（`validate` 与 `smoke_test` 都支持）：

`python tools\rom_pack_validate.py --data-root data --game emerald --lang en --platform gba --json-out out\rom-pack-report.json`

`python tools\rom_pack_smoke_test.py --data-root data --game emerald --lang en --platform gba --json-out out\rom-pack-smoke.json`

`validate` 当前会校验：

- `game/<game>/<lang>/` 基础目录与平台必需文件（GBA: `chars.lua` + `memory.lua`；GB: 额外 `fonts.lua`）
- `memory.lua` 中 `core_file` 赋值是否可解析
- `game/common/<core_file>.lua` 是否存在
- 可选文件（`maps.lua`、`sprites.lua`、`core.lua`、`game/<game>/main.lua`）存在性提示

`smoke_test` 当前会校验：

- `validate` 先通过（否则直接失败）
- `memory.lua` 的 `RAM_*` 符号数量（默认至少 3 个）
- 可配置必需符号（`--require-symbol` 可重复）
- `chars.lua` 是否存在有效内容（非注释行）

- `--force` 覆盖已有模板文件
- `--platform gb` 时会额外创建 `fonts.lua` 模板

## 后续想法

### 自动行走（Auto-walk）

当前 **P** 路点寻路只**朗读**步骤（`speak_path` → `tolk.output` → 实际为 `socket_voice`），**不会**代按方向键。

**可能方向：**可选 BizHawk 专用模式，通过 **`joypad.set`** 注入输入并加保护开关。

---

## 致谢与参考

| 名称 | 链接 | 说明 |
|------|------|------|
| **pokemon-access** | [github.com/nuive/pokemon-access](https://github.com/nuive/pokemon-access) | 功能与行为对照；`POKEMON_ACCESS_DATA_PATH` / 默认 `data/` |
| **BizHawk / EmuHawk** | [github.com/TASEmulators/BizHawk](https://github.com/TASEmulators/BizHawk) | 模拟器与 Lua API |
| **PokemonEmeraldAccess** | [github.com/N0N0CE/PokemonEmeraldAccess](https://github.com/N0N0CE/PokemonEmeraldAccess) | Socket 语音架构参考；[介绍页](http://n0n0ce.free.fr/) |

以上项目各自保留原许可证与版权声明。对照仓库用于核对行为时以其为准；本仓库自研部分以本仓库实现与文档为准。
