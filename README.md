# pokemon-access-bizhawk

在 [BizHawk](https://github.com/TASEmulators/BizHawk) / NLua 上运行的宝可梦无障碍辅助脚本（**自包含 bundle**）。当前以**官方绿宝石（Emerald）英文**为主；[nuive/pokemon-access](https://github.com/nuive/pokemon-access) 仅作行为与数据对照。

---

## 快速开始

### 你需要准备

| 项 | 说明 |
|----|------|
| **BizHawk** | 建议 2.11 x64；自行下载解压，路径通过环境变量配置（见下） |
| **ROM** | 合法取得的绿宝石 ROM；**不入库**，放在本机任意路径 |
| **语音（可选）** | 与 [PokemonEmeraldAccess](https://github.com/N0N0CE/PokemonEmeraldAccess) 兼容的 socket 接收端；未连接时仍会在控制台输出全文 |

### 启动脚本

1. EmuHawk → **文件 → 打开脚本**，选择本仓库根目录下的 [`pokemon.lua`](pokemon.lua)（须从磁盘加载，不要粘贴进内置编辑器）。
2. 或设置环境变量后运行 [`tools/run_emerald.bat`](tools/run_emerald.bat)（见 [工具与环境变量](#工具与环境变量)）。

### 推荐环境变量（示例）

```bat
set BIZHAWK_HOME=C:\path\to\BizHawk-2.11-win-x64
set POKEMON_ACCESS_ROM=C:\path\to\Pokemon - Emerald Version (USA, Europe).gba
set POKEMON_ACCESS_BIZHAWK_ROOT=C:\path\to\pokemon-access-bizhawk
```

未设置时，`run_emerald.bat` 会尝试在**本 bundle 的上一级目录**查找 `BizHawk-2.11-win-x64\` 与默认 ROM 文件名（仅作便利，非强制布局）。

### 首次启动 checklist

按顺序做一遍即可（可复制到 issue/笔记里自行打勾）：

- [ ] **1. 安装 BizHawk**（建议 2.11 x64），记下解压目录，设为 `BIZHAWK_HOME`（或放在本仓库**上一级**的 `BizHawk-2.11-win-x64\`，供 bat 自动查找）。
- [ ] **2. 准备绿宝石 ROM**（美/欧零售版），路径设为 `POKEMON_ACCESS_ROM`（bat 也会尝试上一级目录下的默认文件名）。
- [ ] **3. 启动脚本（二选一）**  
  - **A.** EmuHawk → **文件 → 打开脚本** → 选中本仓库的 [`pokemon.lua`](pokemon.lua)（必须从磁盘打开，不要粘贴代码）；或  
  - **B.** 在配置好环境变量后双击 [`tools/run_emerald.bat`](tools/run_emerald.bat)。
- [ ] **4. 确认加载成功**：控制台或语音应出现 profile 已加载（如 `Pokemon Access BizHawk：已加载 profile emerald/en…`）。失败时检查是否提示找不到 bundle 路径 → 设置 `POKEMON_ACCESS_BIZHAWK_ROOT`。
- [ ] **5.（可选）语音接收端**：用 `--socket_ip=127.0.0.1 --socket_port=12345` 启动 EmuHawk（bat 已带），并运行与 [PokemonEmeraldAccess](https://github.com/N0N0CE/PokemonEmeraldAccess) 兼容的接收程序；未连接时仍可在 BizHawk **工具 → Lua 控制台** 看到全文。
- [ ] **6. 进游戏后试一句**：在大地图按 **M** 应播报当前地图名；按 **K** 应播报列表当前项。若提示 not on map，需先进入可自由行走的户外场景。

仅验证「脚本能加载、不报错」、不需进游戏时，可运行 [`tools/run_test_load.bat`](tools/run_test_load.bat)，控制台应出现 `[test_load] PASS`。

### 绿宝石常用热键

| 键 | 功能 |
|----|------|
| M | 当前地图名 |
| J / K / L | 地图列表 上一项 / 当前 / 下一项 |
| Shift+J / Shift+L | 切换列表筛选 |
| Shift+K | 将当前项设为自动行走目标 |
| P | 播报到当前项的路径（与 G 共用规划遮罩） |
| Shift+P | 秘传寻路模式切换（仅播报，尚未影响代价） |
| **G** | 自动行走（绕行 NPC、楼梯、传送点） |
| **Shift+G** | 自动行走（允许经过 NPC 格，可能进战斗） |
| O | 自动行走状态 |
| T | 文本朗读（**未完成**） |

自动行走勿用 **F6**：BizHawk 默认 F6 = 读档槽 6。详见 [docs/hotkeys-and-features.md](docs/hotkeys-and-features.md)、[docs/m3-autowalk.md](docs/m3-autowalk.md)。

---

## 读者导航（Route map）

按你的目标选路径；**不必**按 M0→M6 顺序阅读（那是开发排期，不是使用教程）。

| 我想… | 建议步骤 | 主要文档 |
|--------|----------|----------|
| **先跑起来** | 跟 [首次启动 checklist](#首次启动-checklist) 打勾 | [快速开始](#快速开始)、[工具与环境变量](#工具与环境变量) |
| **日常玩绿宝石** | 记 M/J/K/L → Shift+K 设目标 → G 行走；遇 NPC 挡路试 Shift+G | [hotkeys-and-features.md](docs/hotkeys-and-features.md) |
| **验收自动行走（M3）** | 按清单逐项在游戏里测，勾选通过/失败 | [m3-autowalk.md](docs/m3-autowalk.md)（**回归 checklist**） |
| **改代码 / 提 PR** | 读边界与架构 → 动 `src/` → 必要时跑 `run_test_load.bat` | [development-rules.md](docs/development-rules.md)、[architecture.md](docs/architecture.md)、[src/README.md](src/README.md) |
| **适配新 ROM / 魔改** | SHA1 → `profile_init` → 校验 TOML → 必要时改 `data/game/` | [rom-profiles-schema.md](docs/rom-profiles-schema.md)、[rom-hacking-tools-workflow.md](docs/rom-hacking-tools-workflow.md)（未验证） |
| **查 BizHawk Lua API** | compat + 可选克隆 BizHawk 源码对照 | [bizhawk-host-api.md](docs/bizhawk-host-api.md) |

**和下面「里程碑表」的分工：** 里程碑 = 仓库**做到了哪一阶段**；本表 = 你**现在要完成什么事、看哪份 doc**。详细测试项只在 [m3-autowalk.md](docs/m3-autowalk.md) 展开，根 README 不重复逐条 checklist。

---

## 里程碑与完成度

| 里程碑 | 状态 | 说明 |
|--------|------|------|
| **M0** 仓库整理 | 已完成 | 目录清点脚本在 `tools/m0_*.ps1` |
| **M1** 原生引擎切换 | 已完成 | 仅 `pokemon.lua` → `src/main.lua`；legacy 归档于 `_trash/m1-legacy-engine/` |
| **M2** ROM Profile（TOML） | 已完成 | `profiles/` + `profile_loader`；工具 `profile_validate` / `profile_init` |
| **M3** 自动行走闭环 | **代码已完成，待实机回归** | BFS、`path_grid` 遮罩、G/Shift+G、暂停/恢复；见 [m3-autowalk.md](docs/m3-autowalk.md) 清单 |
| **M4** Companion / OCR | 未开始 | 规范中列为 M3+ |
| **M5** 高级寻路 | 未开始 | A*、跳崖墙、训练师视线、道馆机关、避草 |
| **M6** 全量朗读 | 未开始 | 完整 `get_textbox` / 窗口文本 |

---

## 功能清单（绿宝石 · 原生引擎）

### 已完成

- Socket 语音（`comm.socketServerSendBytes`，非 Tolk DLL）
- ROM 包加载：`data/game/` + `rom_pack_loader` + `rom_env_bootstrap`
- SHA1 匹配 TOML profile（`profiles/gen3/emerald/...`）
- 地图名、对象列表（传送点 / 连接 / 路牌 / NPC）与 J/K/L 导航
- 路径播报（P）与自动行走（G / Shift+K 设目标）
- `path_grid`：绕行事件 warp、WARP/HOLE 地砖、NPC 占格（策略可切换）
- 自动行走：战斗/菜单/对话暂停、ESC/方向键中断、卡住重规划
- 上游热键 M/J/K/L/T/P（T 为占位提示）

### 未完成或仅部分实现

| 能力 | 状态 |
|------|------|
| **T** 对话框 / 窗口文本朗读 | 未移植 `gba.lua` 的 `get_textbox` |
| **Shift+P** 秘传对 BFS 代价的影响 | 仅模式播报 |
| 虚拟摄像机 D/G/R/V/F、坐标 Y、战斗 H 等 | 未加载完整 `gba.lua` |
| 训练师**视线**遇敌规避 | 未实现；Shift+G 仅允许踩 NPC 格 |
| 到达路牌/时钟后**自动按 A** | 未实现 |
| 道馆机关（旋转门、开关等） | `rse.lua` 有部分钩子，未接入 native 列表/遮罩 |
| A*、跳崖/单向墙完整判定 | M5 |
| 其它世代 ROM | `data/game/` 有表，引擎未主打 |
| 魔改 ROM 系统化适配 SOP | 可手写单 SHA1 profile；流程文档 **未验证** |
| 游戏内 M3 回归签字 | 需维护者按清单自测 |

---

## 引擎启动链

1. [`pokemon.lua`](pokemon.lua) — 路径解析、`package.preload["tolk"]` → [`src/socket_voice.lua`](src/socket_voice.lua)
2. [`compat_bizhawk.lua`](compat_bizhawk.lua) — 内存读写字面量别名
3. [`src/data_root.lua`](src/data_root.lua) — `data/` 或 `POKEMON_ACCESS_DATA_PATH`
4. [`src/main.lua`](src/main.lua) — profile 加载、热键、`auto_walk` 主循环

调试：`POKEMON_ACCESS_VOICE_DEBUG = true`

---

## 目录结构

| 路径 | 作用 |
|------|------|
| `pokemon.lua` | EmuHawk 入口 |
| `compat_bizhawk.lua` | BizHawk API 兼容 |
| `src/` | 原生引擎（`main`、`auto_walk`、`path_grid`、`emerald_field` 等） |
| `data/game/`、`data/message/`、`data/sounds/` | ROM 配置与语音资源 |
| `profiles/` | 按 ROM SHA1 的 TOML profile |
| `docs/` | 架构、热键、M3 测试、ROM 规范 |
| `tools/` | 启动 bat、profile/rom 包校验脚本 |
| `temp/`、`_trash/` | 本地参考与归档（**gitignore，勿提交**） |

---

## 工具与环境变量

### 启动

| 脚本 | 用途 |
|------|------|
| [`tools/run_emerald.bat`](tools/run_emerald.bat) | 带 ROM + Lua + socket 启动 EmuHawk |
| [`tools/run_test_load.bat`](tools/run_test_load.bat) | 仅验证 profile 加载（`POKEMON_ACCESS_TEST_LOAD`） |

### 配置与校验

```text
python tools/profile_validate.py --profile profiles/gen3/emerald/original/default.toml
python tools/profile_init.py --sha1 <40位小写hex> --game emerald --kind modded
python tools/rom_pack_validate.py --data-root data --game emerald --lang en --platform gba
```

### 常用环境变量

| 变量 | 含义 |
|------|------|
| `BIZHAWK_HOME` | BizHawk 发行版目录（含 `EmuHawk.exe`） |
| `POKEMON_ACCESS_ROM` | 绿宝石 ROM 文件路径 |
| `POKEMON_ACCESS_BIZHAWK_ROOT` | 本 bundle 根目录（脚本找不到路径时使用） |
| `POKEMON_ACCESS_DATA_PATH` | 覆盖 `data/` 根目录 |
| `POKEMON_ACCESS_ROM_PROFILES_PATH` | 外置 profile 仓库根目录 |
| `POKEMON_ACCESS_NATIVE_OPTS` | Lua 表：game、autowalk.target、capabilities 等 |
| `POKEMON_ACCESS_AUTO_WALK_TARGET` | `x,y` 自动行走目标 |

### 自动行走配置示例

```lua
POKEMON_ACCESS_NATIVE_OPTS = {
  game = "emerald",
  data = "en",
  required_files = { "chars.lua", "memory.lua" },
  autowalk = {
    target = { x = 10, y = 8 },
    npc_policy = "avoid",
    start_key = "G",
    status_key = "O",
    capabilities = { surf = false },
  },
}
```

---

## 可选本地工作区布局

以下内容**不在**本 git 仓库内，可放在 bundle 同级目录或任意路径，用环境变量指向：

```text
<workspace>/
  pokemon-access-bizhawk/     ← 本仓库
  BizHawk/                  ← 可选：源码对照（见 docs/bizhawk-host-api.md）
  BizHawk-2.11-win-x64/     ← 可选：发行版（gitignore 名示例）
  *.gba                     ← ROM（勿提交）
  temp/pokemon-access/      ← 可选：上游对照克隆
```

---

## 文档索引

| 文档 | 内容 |
|------|------|
| [docs/development-rules.md](docs/development-rules.md) | 开发边界与里程碑定义 |
| [docs/architecture.md](docs/architecture.md) | 架构与数据流 |
| [docs/hotkeys-and-features.md](docs/hotkeys-and-features.md) | 热键与上游对照 |
| [docs/m3-autowalk.md](docs/m3-autowalk.md) | 自动行走与回归清单 |
| [docs/bizhawk-host-api.md](docs/bizhawk-host-api.md) | BizHawk Lua API 与 compat |
| [docs/rom-profiles-schema.md](docs/rom-profiles-schema.md) | Profile TOML 结构 |
| [docs/rom-config-compatibility.md](docs/rom-config-compatibility.md) | Rom 包兼容策略 |
| [docs/rom-reference-sources.md](docs/rom-reference-sources.md) | pokeemerald 等参考源 |
| [docs/rom-hacking-tools-workflow.md](docs/rom-hacking-tools-workflow.md) | 改版工具流程（**未验证**） |
| [src/README.md](src/README.md) | `src/` 模块说明 |

---

## 致谢

| 项目 | 说明 |
|------|------|
| [pokemon-access](https://github.com/nuive/pokemon-access) | 数据与行为对照 |
| [BizHawk](https://github.com/TASEmulators/BizHawk) | 模拟器 |
| [PokemonEmeraldAccess](https://github.com/N0N0CE/PokemonEmeraldAccess) | Socket 语音协议参考 |
| [pret/pokeemerald](https://github.com/pret/pokeemerald) | ROM 结构对照 |
