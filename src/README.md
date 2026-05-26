# `src/` — BizHawk 原生引擎

与宿主强相关、与 `data/game/` ROM 表解耦的逻辑。

## 模块

| 文件 | 作用 |
|------|------|
| [`data_root.lua`](data_root.lua) | 解析 `data/` 或 `POKEMON_ACCESS_DATA_PATH` |
| [`profile_loader.lua`](profile_loader.lua) | 按 ROM SHA1 选 TOML profile，再调 `rom_pack_loader` |
| [`profile_toml.lua`](profile_toml.lua) | 纯 Lua TOML 子集解析 |
| [`rom_pack_loader.lua`](rom_pack_loader.lua) | 按约定顺序加载 Rom 配置到隔离 `env` |
| [`rom_env_bootstrap.lua`](rom_env_bootstrap.lua) | 补齐 `rse.lua` 依赖的全局函数 |
| [`main.lua`](main.lua) | 主循环：Rom 包 + 热键 + `auto_walk` |
| [`socket_voice.lua`](socket_voice.lua) | Socket 语音（命令字节 2，无 Tolk DLL） |
| [`emerald_field.lua`](emerald_field.lua) | 地图对象 RAM 扫描（warp / signpost / object） |
| [`map_navigation.lua`](map_navigation.lua) | J/K/L 列表导航 |
| [`pathfind_voice.lua`](pathfind_voice.lua) | P 键路径播报 |
| [`path_grid.lua`](path_grid.lua) | 寻路危险格遮罩（warp、楼梯、NPC） |
| [`movement_rules.lua`](movement_rules.lua) | 地形 / HM / 徽章通行规则 |
| [`auto_walk.lua`](auto_walk.lua) | 自动行走（BFS、`joypad.set`、暂停/恢复） |
| [`hotkeys.lua`](hotkeys.lua) | M/J/K/L/T/P 等上游热键 |
| [`input_keys.lua`](input_keys.lua) | `input.get()` 键名归一化 |

## 外部路径

```lua
POKEMON_ACCESS_DATA_PATH = [[C:\path\to\custom-data-root]]
POKEMON_ACCESS_ROM_PROFILES_PATH = [[C:\path\to\profiles-repo]]
```

须包含 `game/<作品>/<语言>/memory.lua`（例如自建的 Rom 包目录）。

## 配置

`POKEMON_ACCESS_NATIVE_OPTS` — 见根目录 [README.md](../README.md)。

`POKEMON_ACCESS_VOICE_DEBUG = true` — 打印 socket 连接状态。
