# pokeemerald（pret）参考摘要

工作区中的 `pokeemerald/` 为 [pret/pokeemerald](https://github.com/pret/pokeemerald) 绿宝石**官方反编译**工程。本文记录对 ROM 适配有用的结构与提取方向；完整细节以仓库源码为准。

## 定位

- 可编译出与官方 ROM 一致的 `pokeemerald.gba`（SHA1 见仓库 README）。
- **仅覆盖绿宝石（RSE）**；其他世代需 pret 的 `pokefirered`、`pokecrystal` 等。
- **只作资料**，不得成为 `pokemon-access-bizhawk` 运行时依赖。

## 顶层目录（与适配相关）

| 路径 | 内容 |
|------|------|
| `data/maps/` | 约 **518** 张地图，每图 `map.json` + 脚本 |
| `data/layouts/` | `map.bin` / `border.bin`（运行时地图格） |
| `data/tilesets/` | 主/次 tileset、`metatile_attributes.bin` |
| `data/scripts/` | 事件脚本 |
| `data/text/` | 字符串（汉化对照） |
| `include/` | 结构体、常量（`global.h`、`global.fieldmap.h`、`constants/*`） |
| `src/` | 运行时逻辑（`fieldmap.c`、`metatile_behavior.c`、`overworld.c` 等） |
| `tools/` | `mapjson`、`gbagfx` 等构建工具（可借鉴管线思路） |

## 地图格编码（与 BizHawk 读内存一致）

见 `include/global.fieldmap.h`：

| 位域 | 含义 |
|------|------|
| 0–9 | metatile id |
| 10–11 | collision |
| 12–15 | elevation |

与 bundle 内 `gba.lua` / `src/auto_walk.lua` 使用的 **16 位 word** 一致。  
地图缓冲坐标有 **`MAP_OFFSET = 7`**，读块时常用 `(x+7, y+7)`。

## Metatile 行为（寻路 / HM 金标准）

- 枚举：`include/constants/metatile_behaviors.h`（`MB_POND_WATER`、`MB_DEEP_WATER`、`MB_WATERFALL` 等）。
- 判定：`src/metatile_behavior.c`
  - `MetatileBehavior_IsSurfableWaterOrUnderwater` — `TILE_FLAG_SURFABLE`
  - `MetatileBehavior_IsDiveable` — `MB_INTERIOR_DEEP_WATER` / `MB_DEEP_WATER` / `MB_SOOTOPOLIS_DEEP_WATER`
  - 瀑布、不可浮上等另有专用函数

优于在 `rse.lua` 里写死 `WATER_TILES` 表：魔改常改图块编号，**behavior 语义更稳定**。

## 剧情与徽章

- `include/constants/flags.h`：如 `FLAG_RECEIVED_HM_SURF`、`FLAG_RECEIVED_HM_DIVE`、`FLAG_RECEIVED_HM_WATERFALL`
- 与 `BADGE_SURF` + `has_badge` 可组合为 native `movement_rules` 的「能力 + 剧情」模型

## SaveBlock1（校验 memory.lua）

`include/global.h` 中 `struct SaveBlock1` 节选：

| 偏移 | 字段 | bundle `memory.lua` |
|------|------|---------------------|
| `0x00` | `pos` (x, y) | `RAM_PLAYER_X` / `RAM_PLAYER_Y` |
| `0x04` | `location` | `RAM_MAP_GROUP` / `RAM_MAP_NUMBER` |
| `0x1270` | `flags[]` | `RAM_FLAGS` |
| `0x139C` | `vars[]` | `RAM_VARS` |

运行时指针（在 `src/` 中广泛使用）：`gSaveBlock1Ptr`、`gMapHeader`、`gPlayerAvatar` 等，对应 bundle 中 `RAM_SAVEBLOCK1_POINTER`、`RAM_MAP_HEADER_POINTER` 等。

## map.json 可提取字段

示例：`data/maps/LittlerootTown/map.json`

- `id`（`MAP_*`）、`layout`、`connections`
- `object_events`、`warp_events`、`coord_events`、`bg_events`
- `map_scripts`（含潜水等钩子，见 `constants/map_scripts.h`）

可用于：地图名表、warp 表、对象列表、潜水点白名单。

## 建议提取清单（后续工具）

1. `MB_*` / surfable 表 → `movement_rules` 或 `behaviors.json`
2. `map.json` 索引 → `out/emerald-map-index.json`
3. `flags.h` / `vars.h` → 机器可读索引
4. 与 `data/game/emerald/en/memory.lua` 的 **SaveBlock 偏移自动 diff** 报告

## 与 pokeemerald-expansion 的分工

| 场景 | 用哪个 |
|------|--------|
| 官方 ROM、pret 对齐的地址包 | **本仓库（pokeemerald）** |
| 现代 RHH 改版、汉化模板 | [pokeemerald-expansion-reference.md](pokeemerald-expansion-reference.md) |

总览见 [rom-reference-sources.md](rom-reference-sources.md)。
