# ROM 参考源总览

本文汇总工作区内**仅作资料对照**的外部仓库，以及它们与 `pokemon-access-bizhawk` 的关系。运行时只依赖本 bundle；不得 `dofile` 或硬编码依赖这些目录。

## 参考源一览

| 目录 / 仓库 | 链接 | 主要用途 | 详细文档 |
|-------------|------|----------|----------|
| `pokemon-access/` | [nuive/pokemon-access](https://github.com/nuive/pokemon-access) | 无障碍行为、热键、菜单流程对照 | — |
| `PokemonEmeraldAccess/` | [N0N0CE/PokemonEmeraldAccess](https://github.com/N0N0CE/PokemonEmeraldAccess) | BizHawk + Socket 语音架构对照 | [emerald-access-comparison.md](emerald-access-comparison.md) |
| `pokeemerald/` | [pret/pokeemerald](https://github.com/pret/pokeemerald) | **官方绿宝石**反编译：地址、地图格、metatile、SaveBlock | [pokeemerald-reference.md](pokeemerald-reference.md) |
| `pokeemerald-expansion/` | [rh-hideout/pokeemerald-expansion](https://github.com/rh-hideout/pokeemerald-expansion) | **现代改版模板**（RHH）：迁移差异、工具生态、魔改结构 | [pokeemerald-expansion-reference.md](pokeemerald-expansion-reference.md) |

## ROM 适配档位（双轨）

适配时必须声明目标 ROM 属于哪一档，**不可混用地址表**。

| 档位 ID | 典型 ROM | 参考仓库 | 说明 |
|---------|----------|----------|------|
| `vanilla_emerald` | 官方绿宝石、与 pret 布局一致的改版 | `pokeemerald/` | 与 bundle 内 `data/game/emerald` 的 `memory.lua` 基线最接近 |
| `expansion` | 基于 RHH pokeemerald-expansion 的 hack（含多数现代汉化/魔改模板） | `pokeemerald-expansion/`（**固定 tag**，如 `expansion/1.15.2`） | SaveBlock、ROM 布局、行为常与 pret 不同；需单独 offset / 规则 profile |

未声明档位时，工具链与 native 引擎默认按 **`vanilla_emerald`** 理解；对用户提供的 Expansion 系 ROM 必须显式切换或检测。

## 与 bundle 内组件的对应

```mermaid
flowchart TB
  subgraph refs["工作区参考（只读）"]
    PE[pokeemerald]
    PEX[pokeemerald-expansion]
    PA[pokemon-access]
  end

  subgraph biz["pokemon-access-bizhawk"]
    TOOLS[tools/rom_pack_*]
    MR[src/movement_rules.lua]
    AW[src/auto_walk.lua]
    DATA[data/game/...]
  end

  PE -->|基线地址/behavior| DATA
  PE -->|校验/导出| TOOLS
  PEX -->|魔改差异/diff| TOOLS
  PEX -->|扩展 behavior| MR
  PA -->|行为对照| DATA
  MR --> AW
```

| 本仓库模块 | pret `pokeemerald` | `pokeemerald-expansion` |
|------------|-------------------|-------------------------|
| `data/game/emerald/en/memory.lua` | 对照 `SaveBlock1` / 指针 | 仅作 diff，**不可默认套用** |
| `src/movement_rules.lua` | `metatile_behavior.c` + `MB_*` | 同上 + `include/config/*.h` 特性开关 |
| `tools/rom_pack_validate.py` 等 | 目录布局、`core_file` 链 | 地图 JSON 形态类似，条数/字段可能更多 |
| 自动行走 BFS | 地图格 16 位编码、+7 偏移 | 机制相同，behavior/flag 集合可能扩展 |

## 提取物应落在哪里

从参考仓库提取的内容，**必须**进入本 bundle，并注明来源与版本：

| 提取类型 | 建议落点 |
|----------|----------|
| RAM/ROM 常量 | `data/game/<game>/<lang>/memory.lua` 或独立 `rom_profiles/<id>/`（未来） |
| 水面/HM/潜水 behavior | `movement_rules` 配置或生成的 `behaviors.json` |
| 地图/warp/连接索引 | `out/` 报告或 `data/game/.../maps.lua` 增补 |
| flag/var 索引 | `docs/` 或 `tools/` 生成的 JSON |

禁止：启动器或 `src/main.lua` 运行时 `loadfile` 参考仓库路径。

## 外部改版工具（成品 ROM 验证）

无源码、仅 `.gba` 时，可用社区改版工具辅助核对 **字符字典**（→ `chars.lua`）与 **字库图块偏移**（人工记录）。工具为外部依赖，不入库。

- **[rom-hacking-tools-workflow.md](rom-hacking-tools-workflow.md)** — 工具一览、推荐验证流程、与 bundle 落点对照  
- **验证状态：** 该文档中的 GUI 操作步骤 **未验证**；仓库内 `tools/rom_pack_*` / `profile_validate.py` 仍以脚本校验为准。

## 相关文档

- [development-rules.md](development-rules.md) — 项目边界与里程碑  
- [rom-config-compatibility.md](rom-config-compatibility.md) — Rom 包加载契约  
- [rom-hacking-tools-workflow.md](rom-hacking-tools-workflow.md) — 改版工具与验证流程（**未验证**）  
- [pokeemerald-reference.md](pokeemerald-reference.md) — pret 反编译结构摘要  
- [pokeemerald-expansion-reference.md](pokeemerald-expansion-reference.md) — Expansion 改版模板摘要  

## 后续工具（规划）

- `rom_profile` 字段：写入 validate/smoke 报告（`vanilla_emerald` / `expansion-1.15.2`）  
- pret ↔ expansion 自动 diff 脚本（SaveBlock、`metatile_behavior`、地图 JSON）  
- 可选：根据 ROM 特征或用户配置选择 offset 包  
