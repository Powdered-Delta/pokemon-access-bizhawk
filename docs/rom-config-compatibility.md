# Rom 配置兼容：摆脱「上游引擎 Lua」、保留「数据布局与行为」

本文说明：如何在 **不再依赖** `data/pokemon.lua`、`data/gba.lua`、`data/gb.lua` 等大块**宿主引擎**的前提下，仍然 **兼容 pokemon-access 风格的 Rom 侧文件布局**，并在产品上追求 **操作逻辑与上游一致**（热键、菜单流程、播报粒度等——由自研引擎逐项对齐）。

---

## 1. 两层「依赖」分清

| 层次 | 内容 | 目标 |
|------|------|------|
| **引擎 Lua** | 原上游 `pokemon.lua` / `gba.lua` 等 | **已由 `src/` 自研替代**（M1 起不再加载；归档于 `_trash/m1-legacy-engine/`）。 |
| **Rom 配置包** | `game/<游戏>/<语言>/` 下的 `memory.lua`、`chars.lua`、`maps.lua`、`sprites.lua` 等；以及 `game/common/<core>.lua`、`game/<游戏>/main.lua`、可选 `expansion`、`core.lua` | **保持路径与加载顺序兼容**，便于沿用社区已有表、或从上游 diff；内容多为 **常量与表**，形式上仍是 Lua。 |

「摆脱对他的 **Lua** 的依赖」在工程上通常指 **第一层**；第二层若仍用 `.lua` 文件，那是 **Rom 数据的一种载体**（与用 JSON 描述地址表等价，只是语法是 Lua）。若你希望连这一层也改成纯数据格式，需要 **迁移/导出**（见 §5）。

---

## 2. 与上游一致的目录与加载顺序（契约）

与 `data/pokemon.lua` 中 `load_game` / `load_data` 对齐（路径分隔由宿主使用 `\\` 或 `/`，实现里用 `package.config`）：

1. `game/<game>/<data>/` + **`REQUIRED_FILES`**（由平台定义：`gba.lua` 为 `chars.lua`、`memory.lua`；`gb.lua` 多 `fonts.lua`）。  
2. `game/common/<core_file>.lua`（`core_file` 由 `memory.lua` 等写入，如 Emerald 的 `rse`）。  
3. `game/<game>/main.lua`（若存在）。  
4. `game/expansion/<game>/<name>.lua`（若 `expansion_files` 非空）。  
5. `load_data` 阶段：`maps.lua`、`sprites.lua`（缺则部分支持）。  
6. 同语言目录下可选 `core.lua`。

自研引擎应 **复刻上述顺序** 调用 [`src/rom_pack_loader.lua`](../src/rom_pack_loader.lua)，或自行实现等价逻辑。

---

## 3. 推荐运行时模型

```mermaid
flowchart LR
  subgraph engine["自研引擎 src/*.lua"]
    MAIN[main / 循环 / 热键]
    BIZ[compat 已注入的 memory / event]
  end

  subgraph rom["Rom 配置包（兼容布局）"]
    MEM[memory.lua]
    MAP[maps.lua]
    DOT[...]
  end

  MAIN -->|rom_pack_loader 隔离环境| rom
  rom -->|RAM_* 等常量| MAIN
  MAIN --> BIZ
```

- 使用 **`loadfile(..., "t", env)`** 把 Rom 包加载进 **独立表 `env`**，`__index` 指向 `_G`，这样配置里可读到 `memory.readbyte` 等，**新全局**（如 `RAM_PLAYER_X`）落在 `env` 内，便于序列化、单测与避免污染主引擎。  
- 自研引擎只依赖 **`env` 内约定字段**（例如所有 `RAM_*`），而不 `dofile` 上游 `pokemon.lua`。

实现参考：**[`src/rom_pack_loader.lua`](../src/rom_pack_loader.lua)**。

---

## 4. 「操作逻辑一致」指什么

指 **玩家可感知行为** 与 pokemon-access 对齐，而非代码逐行相同。建议维护对照清单，例如：

- 热键布局（M / J、K、L、T、P 等）与模式切换；  
- 菜单层级与朗读时机；  
- 路点寻路是否仅播报、是否将来支持自动行走等。

行为规格可单独写在 `docs/` 或 OpenSpec 里；实现落在自研引擎，**Rom 包只提供地址与地图常量**。

---

## 5. 边界与后续：混合文件

- **`game/common/rse.lua`（及同类）** 中除常量外，往往还有 **函数与逻辑**；严格说不是「纯 Rom 配置」。长期可：  
  - 把常量抽到 `rom_constants.lua` / JSON；或  
  - 继续用 loader 加载进 `env`，但把「逻辑」逐步迁到 `src/`。  
- **`game/<game>/main.lua`** 常为游戏特化逻辑，迁移时按作品拆分。

### 5.1 外部 ROM 参考源（工作区）

本工作区可包含 pret **`pokeemerald/`** 与 RHH **`pokeemerald-expansion/`**（建议 expansion 固定 **release tag**），用于辅助绿宝石适配，但**不得**成为运行时依赖。

| 档位 | 参考仓库 | 适用 ROM |
|------|----------|----------|
| `vanilla_emerald` | `pokeemerald/` | 官方绿宝石、与 pret 布局一致的改版 |
| `expansion` | `pokeemerald-expansion/` | 基于 Expansion 的现代 hack / 汉化模板 |

提取的数据应落成本 bundle 的 `data/`、`out/` 或生成配置，并记录来源与版本。

**详细说明：** [rom-reference-sources.md](rom-reference-sources.md)、[pokeemerald-reference.md](pokeemerald-reference.md)、[pokeemerald-expansion-reference.md](pokeemerald-expansion-reference.md)。成品 ROM 核对 `chars.lua` 时见 [rom-hacking-tools-workflow.md](rom-hacking-tools-workflow.md)（外部工具步骤 **未验证**）。

---

## 6. 切换引擎入口（已实现）

根目录 `pokemon.lua` 启动器支持：

- 入口仅 **`dofile(bundle .. "src/main.lua")`**（见 [`pokemon.lua`](../pokemon.lua)）。  
- 语音由 [`src/socket_voice.lua`](../src/socket_voice.lua) 经 **`comm.socketServerSendBytes`** 发出；`package.preload["tolk"]` 仅为模块名兼容（无 Tolk DLL）。

自研逻辑在 **`src/main.lua`** 中扩展；Rom 包仍由 **`rom_pack_loader.lua`** 按 §2 顺序加载。
