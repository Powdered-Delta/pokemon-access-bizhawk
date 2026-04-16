# `src/` — BizHawk 侧核心（迁出层）

本目录放 **与宿主强相关、与具体游戏数据树解耦** 的逻辑；游戏脚本与资源默认在仓库根下的 [`../data/`](../data/)（与 [nuive/pokemon-access](https://github.com/nuive/pokemon-access) 同布局，便于对照与 diff）。

## 模块

| 文件 | 作用 |
|------|------|
| [`data_root.lua`](data_root.lua) | 解析数据根路径：优先 `POKEMON_ACCESS_DATA_PATH`（可指向外部 pokemon-access 克隆），否则使用 `./data/`。由根目录 `pokemon.lua` 在设置 `POKEMON_ACCESS_BUNDLE_ROOT` 后 `loadfile` 调用。 |
| [`rom_pack_loader.lua`](rom_pack_loader.lua) | 按上游 `load_game` / `load_data` 顺序，把 `game/<作品>/<语言>/` 等 **Rom 配置** 加载进独立 `env`（`loadfile(...,"t",env)`），供自研引擎消费，**不**加载 `pokemon.lua` / `gba.lua` 大块引擎。说明见 [docs/rom-config-compatibility.md](../docs/rom-config-compatibility.md)。 |

## 外部 pokemon-access 配置 / 数据路径

在加载脚本前设置（全局或环境变量均可）：

`POKEMON_ACCESS_DATA_PATH = [[D:\path\to\pokemon-access]]`

要求该目录下存在 **`pokemon.lua`**，且其下仍有 **`game/`、`message/`、`sounds/`** 等与上游仓库相同的相对布局。这样可使用 **另一份** pokemon-access 工作副本作为数据与文案来源，而无需把该克隆放进本 bundle。

未设置或路径无效时，自动使用本仓库内的 **`data/`**。

## 原生引擎（`POKEMON_ACCESS_ENGINE=native`）

与 [PokemonEmeraldAccess](https://github.com/N0N0CE/PokemonEmeraldAccess) 一致：**不经过 Tolk**；播报走 **`comm.socketServerSendBytes`**，需用 **`--socket_ip` / `--socket_port`** 启动 EmuHawk，并运行兼容的外部接收进程（见对方仓库中的 bat 与 *sound controller*）。

| 文件 | 作用 |
|------|------|
| [`main.lua`](main.lua) | 原生入口：用 [`rom_pack_loader.lua`](rom_pack_loader.lua) 加载 Rom 包，用 [`socket_voice.lua`](socket_voice.lua) 输出；当前为占位主循环（`while true do emu.frameadvance()`）。 |
| [`socket_voice.lua`](socket_voice.lua) | 复刻 EmeraldAccess 的 `lua_string_to_data_string`（命令字节 **2**）+ `comm.socketServerSendBytes`；未连接时仅 `console.writeline`。 |

可选全局 **`POKEMON_ACCESS_NATIVE_OPTS`**：`{ game="emerald", data="en", required_files={"chars.lua","memory.lua"}, expansion_files=nil }`。未设置时默认绿宝石英文 GBA 包。

调试：`POKEMON_ACCESS_NATIVE_VOICE_DEBUG = true` 时多打一行 socket 连接状态。

## 后续

自研主循环在 `main.lua` 中扩展；`data_root.lua` 仍负责数据根；legacy 模式仍 `dofile(data/pokemon.lua)`。
