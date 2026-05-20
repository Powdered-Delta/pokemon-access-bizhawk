# 开发规范（v1）

本文定义 `pokemon-access-bizhawk` 的开发边界与验收标准，确保项目从“参考/过渡”收敛到“BizHawk 下自研可交付产品”。

## 1. 项目边界（必须）

- `pokemon-access/`、`PokemonEmeraldAccess/`、`pokeemerald/`、`pokeemerald-expansion/` 仅用于**思路、架构、行为、ROM 资料对照**。
- 实际开发、提交、发布内容必须位于 `pokemon-access-bizhawk/`。
- 运行时依赖必须来自 `pokemon-access-bizhawk/`，不得把参考目录作为必需运行路径。
- 绿宝石 ROM 资料采用**双轨参考**：pret [pokeemerald](https://github.com/pret/pokeemerald)（官方基线）与 [pokeemerald-expansion](https://github.com/rh-hideout/pokeemerald-expansion)（现代改版模板）；详见 [rom-reference-sources.md](rom-reference-sources.md)。

## 2. 引擎与代码来源（必须）

- 除 ROM 配置相关文件外，不直接运行参考项目引擎脚本。
- 允许沿用/兼容的范围：`game/<game>/<lang>/` 下地址表、常量表、字符表、地图表等“ROM 配置包”语义内容。
- 禁止作为长期方案的做法：
  - 直接 `dofile` 参考项目 `pokemon.lua` / `gba.lua` / `gb.lua` 等主引擎脚本；
  - 通过兼容层长期维持“旧引擎可跑”作为产品主路径。
- 自研引擎应以 `src/` 为主，ROM 配置通过 `src/rom_pack_loader.lua` 或等价机制加载到隔离环境。

## 3. 目标能力（必须）

### 3.1 BizHawk 运行能力

- 在 BizHawk（EmuHawk）中可稳定启动、运行、播报。
- 语音输出与外置接收端协议明确，失败时有可诊断提示（连接状态、错误原因、回退行为）。

### 3.2 汉化 / 魔改 ROM 适配能力

- 提供面向明眼用户的 ROM 适配工具链（至少具备初始化、校验、回归检查）。
- 提供可复现的操作流程文档：输入（ROM/配置）→ 处理步骤 → 输出（可运行配置/报告）。
- 适配流程应支持“新增语言包/魔改地址变化”并输出明确的缺失项与错误项。
- 适配须声明 **ROM 档位**（`vanilla_emerald` / `expansion-<tag>`），禁止将 pret 对齐的地址表默认用于 Expansion 系 ROM。

### 3.3 一键自动寻路并走到目标

- 自动寻路不仅“计算/播报路径”，还需执行移动输入直到到达目标或明确失败。
- 必须具备最小安全机制：
  - 可中断（用户随时接管）；
  - 卡住检测与重规划；
  - 场景切换（战斗/对话/菜单）处理；
  - 失败后可恢复到可控状态并给出提示。

## 4. 当前偏差（截至本规范版本）

- **M1 已完成：** 已移除 `legacy` 引擎、`stubs/`、上游 `data/pokemon.lua` / `gba.lua` 等（归档于 `_trash/m1-legacy-engine/`）。
- `compat_bizhawk.lua` 仍提供内存读写字面量别名（ROM 表依赖）；长期可收敛为仅 `memory.read_u*_le` 直调。
- native 已有自动行走初版（热键触发、卡住重规划、可中断），但仍缺少与真实障碍/完整寻路网格深度联动，覆盖面需继续扩展。
- ROM profile 已支持 SHA1 匹配与 `default.toml` 回退；仍缺少 pret↔expansion 自动 diff、profile 侧车 Lua 目录优先加载。
- `movement_rules` 已接入 surf/dive 等能力开关雏形，尚未从反编译仓库导出完整 behavior 表，也未区分 expansion profile。

## 5. 里程碑验收建议

### M1：引擎切换完成（已完成）

- 入口仅 `dofile(src/main.lua)`；
- 无 `POKEMON_ACCESS_ENGINE=legacy`；
- 上游引擎脚本已移出 `data/`。

### M2：ROM 适配工具链可用（已完成）

- TOML profile：`profiles/` + `POKEMON_ACCESS_ROM_PROFILES_PATH` + [`src/profile_loader.lua`](../src/profile_loader.lua)
- 工具：`profile_validate.py`、`profile_init.py`；既有 `rom_pack_validate.py` / `rom_pack_smoke_test.py`
- 文档：[rom-profiles-schema.md](rom-profiles-schema.md)

### M3：自动行走闭环

- 从目标选择到抵达/失败的完整状态机；
- 覆盖中断、卡住重规划、异常恢复；
- 在至少一个标准 ROM 与一个魔改 ROM 上通过回归。

## 6. 变更约束

- 新增功能优先落在 `pokemon-access-bizhawk/src/` 与 `pokemon-access-bizhawk/docs/`。
- 修改 `data/` 时需标注“ROM 配置变更”还是“临时过渡逻辑”。
- 所有偏离本规范的实现需在 PR/变更说明中给出原因、影响范围、回收计划。

