# 功能与热键（原生引擎 · 绿宝石）

本文对照 [nuive/pokemon-access](https://github.com/nuive/pokemon-access) 上游热键，说明 **pokemon-access-bizhawk** 原生引擎（`src/main.lua`）的当前实现状态。

> **自动行走（M3）** 与上游 **P = 播路径** 分开：上游 `P` 播报方向序列；自动行走默认 **`G`**（`autowalk.start_key` 可改）。**不要用 F6**：BizHawk 默认 F6 = 读档槽 6。

## 上游热键一览

| 键 | 上游功能 | 原生引擎状态 |
|----|----------|----------------|
| **M** | 播报当前地图名 | ✅ `map_navigation.read_map_name` |
| **J** | 地图对象列表上一项 | ✅ |
| **K** | 播报当前列表项 | ✅ |
| **L** | 地图对象列表下一项 | ✅ |
| **Shift+J** | 切换列表筛选（上一类） | ✅ |
| **Shift+L** | 切换列表筛选（下一类） | ✅ |
| **Shift+K** | 将 **K 当前项** 设为自动行走目标（须该项有 x,y） | ✅ 原生扩展 |
| **T** | 朗读对话框 / 窗口文本 | ⏳ 占位提示，待移植 `get_textbox` |
| **P** | 播报到**当前项**的行走方向序列 | ✅ 与 G 共用 `path_grid` 遮罩（`pathfind_voice`） |
| **Shift+P** | 切换寻路是否考虑秘传（HM） | ⚠️ 仅播报模式切换，尚未影响 BFS 代价 |
| （原 M3 用 P） | 自动行走启动 | 现为 **`G`**（默认） |
| **O** | 自动行走状态 | ✅ |
| **ESC / 方向键** | 停止自动行走 | ✅ |

列表项包括：传送点、地图连接、路牌、地图对象（见 `src/emerald_field.lua`）。

## 自动行走（M3，非上游 P）

| 键 | 功能 |
|----|------|
| **G**（默认） | 启动 / 取消；绕行 NPC、传送点、楼梯地砖 |
| **Shift+G** | 同上，但允许路径经过 NPC 格（可能进战斗） |
| **O** | 播报状态、坐标、剩余步数 |
| **ESC** | 强制停止 |
| **方向键** | 手动接管并停止 |

目标见 [m3-autowalk.md](m3-autowalk.md)：**Shift+K**、直接 **G**（列表项有坐标）、或 `autowalk.target` / `POKEMON_ACCESS_AUTO_WALK_TARGET`。

## 配置示例

```lua
POKEMON_ACCESS_NATIVE_OPTS = {
  game = "emerald",
  data = "en",
  autowalk = {
    target = { x = 10, y = 8 },
    start_key = "G",
    status_key = "O",
  },
}
```

## 启动与说明

1. EmuHawk 打开 [`pokemon.lua`](../pokemon.lua)。  
2. 加载 profile 后会执行 [`src/rom_env_bootstrap.lua`](../src/rom_env_bootstrap.lua)，补齐 `rse.lua` 在上游里由 `gba.lua` / `pokemon.lua` 提供的函数（如 `get_custom_name`、`check_window_present`）。  
3. 加载成功后会播报热键摘要（`hotkeys.describe()`）。  
4. 户外大地图：先 **K** 听当前项，**J/L** 切换，**P** 听路径，**M** 听地图名。

离线自检（粗筛 `rse.lua` 外部依赖）：`python tools/rom_env_bootstrap_check.py`

## 已知差异（相对上游）

- 未加载完整 `gba.lua`：无虚拟摄像机 **D/G/R/V/F**、无 **Y** 坐标、无战斗 **H** 等。  
- **T** 文本朗读依赖 `gba.lua` 的 `get_textbox` / 窗口解码，尚未迁入 `src/`。  
- **P** 路径播报为逐步方向名串联，不含上游 HM 指令插入（`clean_path` / `get_hm_command`）。  
- 地图对象列表为 RAM 扫描子集（无 live object 贴图扫描等高级项）。  
- **Shift+K / Shift+M**（重命名）未实现。

## 相关文档

- [m3-autowalk.md](m3-autowalk.md) — 自动行走测试  
- [rom-config-compatibility.md](rom-config-compatibility.md) — 与上游行为对齐原则  
- [README.md](../README.md) — 启动方式  
