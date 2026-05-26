# BizHawk 无障碍脚本（自包含 bundle）

## 项目定位

**BizHawk / NLua 专用**无障碍辅助：自研引擎在 [`src/`](src/)，ROM 地址与地图表在 [`data/game/`](data/game/)（过渡期布局，后续迁到外部 TOML profile 仓库）。

[nuive/pokemon-access](https://github.com/nuive/pokemon-access) 仅作**行为与数据对照**；完整克隆可放在 `temp/pokemon-access/` 或通过 `POKEMON_ACCESS_DATA_PATH` 指向。

## 在 EmuHawk 里打开什么

**Lua 脚本：** [`pokemon.lua`](pokemon.lua)（**文件 → 打开脚本**，须从磁盘路径加载）。

可选：`POKEMON_ACCESS_BIZHAWK_ROOT = [[D:\path\pokemon-access-bizhawk]]`

## 启动流程

1. 注册 `package.preload["tolk"]` → [`src/socket_voice.lua`](src/socket_voice.lua)（**无 Tolk DLL**；`comm.socketServerSendBytes`，需 `--socket_ip` / `--socket_port`）
2. [`compat_bizhawk.lua`](compat_bizhawk.lua) — BizHawk 内存/事件别名
3. [`src/data_root.lua`](src/data_root.lua) — 解析 `data/` 或 `POKEMON_ACCESS_DATA_PATH`（须含 `game/emerald/en/memory.lua`）
4. [`src/main.lua`](src/main.lua) — 原生引擎主循环

**调试语音：** `POKEMON_ACCESS_VOICE_DEBUG = true`

## 热键（native · 绿宝石）

| 键 | 功能 |
|----|------|
| M | 当前地图名 |
| J / K / L | 地图列表 上一项 / 当前 / 下一项 |
| Shift+K | 将当前项设为自动行走目标 |
| Shift+J / Shift+L | 切换列表筛选 |
| P | 播报到当前项的路径（方向序列） |
| Shift+P | 寻路秘传模式切换（播报） |
| T | 文本朗读（**待移植**） |
| **G** | 自动行走（绕行 NPC/楼梯/传送点） |
| **Shift+G** | 自动行走（允许经过 NPC，可能进战斗） |
| O | 自动行走状态 |

详见 [docs/hotkeys-and-features.md](docs/hotkeys-and-features.md)、[docs/m3-autowalk.md](docs/m3-autowalk.md)。

## 自动行走（native）

- **`G`** 绕行启动，**`Shift+G`** 允许经 NPC；**`O`** 状态；**`ESC`** 停止
- 目标：**Shift+K**、列表项 + **G**，或 `autowalk.target` / `POKEMON_ACCESS_AUTO_WALK_TARGET`
- BFS + [`path_grid`](src/path_grid.lua) 遮罩；**P** 播报与 **G** 路径一致；战斗/菜单/对话可暂停后继续

示例：

```lua
POKEMON_ACCESS_NATIVE_OPTS = {
  game = "emerald",
  data = "en",
  required_files = { "chars.lua", "memory.lua" },
  autowalk = {
    target = { x = 10, y = 8 },
    capabilities = { surf = true },
    start_key = "G",
    status_key = "O",
  },
}
```

## 目录说明

| 路径 | 作用 |
|------|------|
| `pokemon.lua` | EmuHawk 入口（仅 native） |
| `compat_bizhawk.lua` | BizHawk API 兼容 |
| `src/` | 引擎、`socket_voice`、`rom_pack_loader`、`auto_walk` 等 |
| `profiles/` | ROM profile TOML（按 SHA1 匹配） |
| `data/game/`、`data/message/`、`data/sounds/` | ROM 配置 Lua 表（由 profile 指向） |
| `tools/` | ROM 包校验与 M0 整理脚本 |
| `temp/`、`_trash/` | 本地参考与归档（gitignore） |

### ROM Profile（TOML，M2）

按 ROM SHA1 自动选择配置：

```text
profiles/gen3/emerald/original/<sha1>.toml
profiles/gen3/emerald/modded/<sha1>.toml
profiles/gen3/emerald/original/default.toml   # 无匹配 SHA1 时的回退
```

外置仓库：`POKEMON_ACCESS_ROM_PROFILES_PATH = [[D:\repos\pokemon-access-profiles]]`

校验 / 新建 profile：

```text
python tools\profile_validate.py --profile profiles\gen3\emerald\original\default.toml
python tools\profile_init.py --sha1 <40位小写hex> --game emerald --kind modded
```

详见 [docs/rom-profiles-schema.md](docs/rom-profiles-schema.md)。

### 外部数据路径（可选）

`POKEMON_ACCESS_DATA_PATH` 可覆盖 `data/` 根目录（须含 `game/<game>/<lang>/memory.lua`）。Profile 的 `[data].root` 默认为 bundle 内 `data/`。

## 文档

- [docs/architecture.md](docs/architecture.md)
- [docs/bizhawk-host-api.md](docs/bizhawk-host-api.md)
- [docs/development-rules.md](docs/development-rules.md)
- [docs/hotkeys-and-features.md](docs/hotkeys-and-features.md) — 功能与热键（含上游 M/J/K/L/T/P）
- [docs/m3-autowalk.md](docs/m3-autowalk.md) — M3 自动行走与回归清单
- [docs/rom-config-compatibility.md](docs/rom-config-compatibility.md)
- [docs/rom-reference-sources.md](docs/rom-reference-sources.md)
- [docs/rom-hacking-tools-workflow.md](docs/rom-hacking-tools-workflow.md) — GBA 改版工具与验证流程（**未验证**）
- [src/README.md](src/README.md)

### ROM 工具链（M2）

```text
python tools\rom_pack_init.py --data-root data --game emerald --lang zh-cn --platform gba
python tools\rom_pack_validate.py --data-root data --game emerald --lang en --platform gba
python tools\rom_pack_smoke_test.py --data-root data --game emerald --lang en --platform gba
```

## 致谢

| 项目 | 说明 |
|------|------|
| [pokemon-access](https://github.com/nuive/pokemon-access) | 数据与行为对照 |
| [BizHawk](https://github.com/TASEmulators/BizHawk) | 模拟器 |
| [PokemonEmeraldAccess](https://github.com/N0N0CE/PokemonEmeraldAccess) | Socket 语音协议参考 |
