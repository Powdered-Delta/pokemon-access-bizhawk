# pokeemerald-expansion（RHH）参考摘要

工作区中的 `pokeemerald-expansion/` 为 [rh-hideout/pokeemerald-expansion](https://github.com/rh-hideout/pokeemerald-expansion) —— 基于 pret `pokeemerald` 的 **ROM hack 开发底座**，多数现代绿宝石改版（含汉化/魔改模板）以此为基础。

## 定位

- **不是**可单独游玩的成品；需自行构建 `pokeemerald.gba`。
- 与**官方绿宝石 ROM 不兼容**（联机仅支持同为 Expansion 系的 hack）。
- 定期合并 pret 上游修复，但 **SaveBlock、ROM 布局、特性** 相对 pret 有累积差异。
- **只作资料**；不得作为 BizHawk 脚本运行时依赖。

## 与 pret pokeemerald 的关系

| 维度 | pret `pokeemerald` | `pokeemerald-expansion` |
|------|-------------------|-------------------------|
| 目标 | 复刻官方 ROM | 改版开发模板 |
| 地址/布局 | 官方基线 | **常已改变**（需固定 **tag** 对照） |
| 地图/脚本 | 原版 518 图 | 可增删改，格式大体延续 JSON + layout |
| 大地图机制 | 原版 | 室内跑步、跟随、昼夜等（可配置） |
| 工具生态 | mapjson 等 | 同上 + **porymap / poryscript / porytiles** 社区标准 |

选用参考仓库时：

- **官方或 pret 对齐 ROM** → 以 [pokeemerald-reference.md](pokeemerald-reference.md) 为准。
- **用户自称「改版 / 汉化 / Expansion 系」** → 以 **本仓库 + 版本 tag** 为准，勿默认套用 bundle 内 pret 对齐的 `memory.lua`。

## 对当前开发「有用」之处

### 1. 现代改版样本（高）

大量 hack 从 Expansion 分叉；适配流程、地图目录、`map.json` 字段、脚本组织方式与 pret 相近但**内容更多**。  
适合作为 M2 工具链与「明眼人操作流程」的**目标形态**参考。

### 2. 迁移与差异（高）

仓库含：

- `migration_scripts/` — 从 pret 迁入 Expansion 的变更
- `asmdiff.sh` — 汇编/构建差异

适合生成报告：**哪些 struct / 常量 / 地图字段相对 pret 变了**，服务魔改 ROM 适配。

### 3. 地形与野外技能（中高）

仍基于 metatile **behavior** 体系（与 pret 同源），但可能增加 behavior、config 开关：

- `include/config/overworld.h`、`general.h`、`save.h` 等
- `src/metatile_behavior.c` 仍有 surf / dive 判定逻辑，周边机制更多

native `movement_rules` 应抽象为「能力 + behavior + flag」，并按 **`rom_profile=expansion`** 加载扩展规则，而非复制一份 `WATER_TILES`。

### 4. 存档结构（高 — 防用错表）

FEATURES 与 `include/config/save.h` 表明：

- SaveBlock / 宝可梦结构可能**扩容或重排**
- 昵称、Tera、额外字段等

**结论：** 对 Expansion 构建的 ROM，不能假设 `RAM_PLAYER_X = 0` 等与 pret 一致；需独立 **offset profile**（未来 `rom_profiles/expansion-1.15.x/`）。

### 5. 调试与测试思路（中）

Expansion 提供 Overworld debug menu、Battle debug、集成测试等 —— 可借鉴为适配自检项（当前地图、坐标、冲浪状态、关键 flag），无需移植其 C 代码。

### 6. 社区工具链（中）

官方文档推荐 [porymap](https://github.com/huderlem/porymap)、[poryscript](https://github.com/huderlem/poryscript)、[porytiles](https://github.com/grunt-lucas/porytiles)，与「JSON + 校验 + 生成」路线一致。

## 用处有限或需警惕

| 点 | 说明 |
|----|------|
| 直接作 BizHawk 地址真值 | Expansion 编译产物布局 ≠ 官方 ROM |
| 替代 pokemon-access 行为对照 | 战斗/菜单大量新机制，与上游无障碍脚本不对齐 |
| 克隆 `master` 不设版本 | 应用 **release tag**（如 `expansion/1.15.2`）做 diff 与文档 |

## 建议工作方式

1. 在工作区克隆时 **固定 tag**，并在适配报告里写 `profile=expansion-1.15.2`（示例）。
2. 短期只 diff 关心路径（相对 pret）：
   - `include/global.h`（SaveBlock）
   - `include/global.fieldmap.h`
   - `src/metatile_behavior.c`
   - `include/constants/flags.h`
   - `data/maps`（格式与数量）
3. 提取结果写入 `pokemon-access-bizhawk` 的 `data/`、`out/` 或生成配置，**不**在运行时读 expansion 路径。
4. 用户 ROM 声明为 Expansion 系时，校验工具应提示「需 expansion profile，当前 memory.lua 可能不适用」。

## 文档与社区

- 功能列表：[FEATURES.md](https://github.com/rh-hideout/pokeemerald-expansion/blob/master/FEATURES.md)
- 安装/构建：[INSTALL.md](https://github.com/rh-hideout/pokeemerald-expansion/blob/master/INSTALL.md)
- 在线文档：<https://rh-hideout.github.io/pokeemerald-expansion/>

## 相关文档

- [rom-reference-sources.md](rom-reference-sources.md) — 参考源总览与 ROM 档位  
- [pokeemerald-reference.md](pokeemerald-reference.md) — pret 官方基线  
- [rom-config-compatibility.md](rom-config-compatibility.md) — Rom 包加载契约  
- [development-rules.md](development-rules.md) — 项目边界  
