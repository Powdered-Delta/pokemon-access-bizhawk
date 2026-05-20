# GBA 改版工具与验证流程（外部参考）

> **验证状态：未验证**  
> 本文档中的工具名称、下载链接、操作步骤与参数名均来自公开资料与社区惯例整理，**尚未在本仓库维护者环境中逐步实操验收**。使用前请自行核对工具版本、ROM 语言/修订版与备份 ROM；步骤有误或界面变更时，以各工具官方说明为准。

本文描述 **成品 GBA ROM（无源码）** 适配时，如何用常见改版工具辅助核对 **字符字典**（`chars.lua`）与 **字库图块偏移**，并与 `pokemon-access-bizhawk` 内数据包、profile 对齐。工具为**外部依赖**，不入库、不参与运行时加载。

## 1. 与本 bundle 的对应关系

| 改版工具里常见对象 | 本仓库落点 | 说明 |
|--------------------|------------|------|
| 字符编码表（字节 → 字符/控制符） | `data/game/<game>/<lang>/chars.lua` | 运行时 RAM/ROM 文本解码依赖此表 |
| 字体图块（Tile / 4bpp 等） | 通常**不**进 Lua 包 | 无障碍以 RAM 文本为主；字库图仅作汉化/改版**人工确认** |
| RAM 指针与结构体偏移 | `memory.lua` 或 profile `[ram]` | 见 [rom-profiles-schema.md](rom-profiles-schema.md) |
| pret `charmap.txt` 等 | 官方绿宝石「真值」对照 | 工作区 `temp/pokeemerald/`（只读） |

**现阶段范围**（见 [development-rules.md](development-rules.md) §1.1）：以 **官方 / pret 对齐绿宝石** 为主；汉化、Expansion 魔改 ROM 须单独建 profile，**不可**默认套用 bundle 内 `en` 的 `chars.lua`。

---

## 2. 工具一览（外部）

以下链接为社区常用入口，**不保证长期有效**。

### 2.1 综合：Hex + 结构化表 + 文本/图像

| 工具 | 链接 | 典型用途 |
|------|------|----------|
| **Hex Maniac Advance (HMA)** | [GitHub](https://github.com/haven1433/HexManiacAdvance) · [Wiki](https://github.com/haven1433/HexManiacAdvance/wiki) | 宝可梦 3 代 R/S/E/FR/LG 专用 Hex；**Pokemon 字符集**、表、文本、部分贴图 |
| **PokéROM Editor** | 社区发布（如 [宝可饭堂资源站](https://game.pokefans.xyz/?p=3683) 等） | 较新的数据/指针/图像编辑（**未验证**与本项目流程的衔接） |

### 2.2 图形 / 字库图块（Tile + 压缩）

| 工具 | 链接 | 典型用途 |
|------|------|----------|
| **CrystalTile 2** | [GameBrew](http://www.gamebrew.org/wiki/CrystalTile2) | Hex + **Tile 模式** 同屏；跳偏移看字库、LZ 搜索（汉化圈常用） |
| **unLZ-GBA** | [Romhacking.net](https://www.romhacking.net/utilities/362/) | 扫描/预览 **LZ77** 压缩图形 |
| **NLZ-GBA Advance** | [Romhacking.net](https://www.romhacking.net/utilities/529/) | LZ/非 LZ 图形、调色板、记录偏移（`.nlz`） |
| **nintenlord GBA Graphics Editor** | [PokeCommunity 帖](https://www.pokecommunity.com/threads/nintenlords-gba-graphics-editor.240270/) | 按指定偏移打开图形（**未验证**） |
| **TileViewer** | [GitHub](https://github.com/YuriSizuku/TileViewer) | 新一代 Tile 查看，可脚本化解码（**未验证**） |

### 2.3 文本 / 脚本

| 工具 | 链接 | 典型用途 |
|------|------|----------|
| **Advance Text** | [Romhacking.net](https://www.romhacking.net/utilities/427/) | 老牌 GBA 宝可梦脚本提取/插入、看对话编码 |

### 2.4 工具索引（非单一软件）

| 资源 | 链接 |
|------|------|
| Hack Rom Tools — GBA | [hackromtools.info](https://www.hackromtools.info/hack-tools-gba/) |
| 月光宝盒改版工具库等合集帖 | 各论坛整理（版本杂乱，**未验证**） |

### 2.5 与 pret 对照（有源码时）

| 资源 | 链接 | 用途 |
|------|------|------|
| pret `pokeemerald` | [GitHub](https://github.com/pret/pokeemerald) | `charmap.txt`、`include/` 偏移与 behavior |
| 工作区副本 | `temp/pokeemerald/`（gitignore） | 本地只读对照，见 [pokeemerald-reference.md](pokeemerald-reference.md) |

---

## 3. 推荐验证流程（未验证）

下列流程为 **建议工作顺序**，用于在「只有 `.gba` 文件」时减少盲目试内存；**每一步均需在目标 ROM 上自行确认**。

```mermaid
flowchart LR
  ROM[目标 .gba]
  ID[SHA1 / 档位]
  HMA[Hex Maniac Advance]
  GFX[CrystalTile2 / NLZ]
  PACK[chars.lua / memory.lua / profile]
  BH[BizHawk + 本脚本]
  ID --> HMA
  ROM --> ID
  ROM --> HMA
  HMA -->|字符表抽样| PACK
  ROM --> GFX
  GFX -->|字库图块目视| HMA
  PACK --> BH
  ROM --> BH
  BH -->|RAM 文本播报| OK[人工抽检]
```

### 3.1 识别 ROM 与档位

1. 计算 ROM **SHA1**（Windows 可用 `CertUtil -hashfile game.gba SHA1` 等）。
2. 在 `profiles/gen3/emerald/` 下查找是否有 `<sha1>.toml`；无则当前回退 `default.toml`（见 [rom-profiles-schema.md](rom-profiles-schema.md)）。
3. 声明档位：`vanilla_emerald`（官方/pret 对齐）或将来 `expansion-<tag>`（**不可**与 pret 表混用）。

**产出：** 已知用哪套 `data/game/...` 与是否需新建 profile。

### 3.2 核对字符字典 → `chars.lua`（优先 HMA）

**目标：** 确认游戏内单字节/多字节文本编码与 bundle 中 `chars` 表一致。

**未验证步骤概要：**

1. 用 **Hex Maniac Advance** 打开目标 `.gba`（须为工具支持的英语 retail 版本；汉化 ROM 可能需不同表，**未验证**）。
2. 在 HMA 中定位一段**已知明文**的游戏文本（开场白、宝可梦中心台词等；具体菜单路径见 HMA Wiki / 社区教程）。
3. 查看 HMA 以 **Pokemon 字符集**（Wiki 称 `""` 格式）显示的十六进制与字符对应。
4. 抽样至少 10～20 个码位（含字母、标点、控制符如 `0xFF` 行尾、动态符 `0xF7` 等），与 `data/game/emerald/en/chars.lua` 逐项对比。
5. 若不一致：以 **该 ROM** 为准更新 `chars.lua`（或新建 `data/game/emerald/<lang>/` 语言目录），并在 profile 中指向对应 `[data]`。

**有 pret 时：** 对照 `temp/pokeemerald/charmap.txt`（或当前 tag 下的 charmap）与 HMA 显示是否一致，作为第三方交叉验证。

**产出：** 更新后的 `chars.lua` 或「确认无需改」记录。

### 3.3 目视字库图块（CrystalTile2 / NLZ）

**目标：** 确认汉化/改版是否替换字库、字库 ROM 偏移是否与文档/补丁说明一致（**不**直接写入本引擎，除非将来做 OCR 兜底）。

**未验证步骤概要：**

1. 从汉化说明、IPS/BPS 补丁 readme 或 HMA 内指针信息取得 **字库或压缩块 ROM 偏移**（十六进制）。
2. 用 **CrystalTile 2** 打开同一 `.gba`：
   - 跳转到该偏移（具体菜单名因版本而异，**未验证**）；
   - 切换到 **Tile / 图块** 视图，设置合适的 bpp（常见 4bpp）与调色板；
   - 目视是否为人可读的字体网格。
3. 若为 LZ77 压缩：先用 **unLZ-GBA** 或 **NLZ-GBA Advance** 解压预览，再在 Tile 工具中查看（压缩格式因改版而异，**未验证**）。

**产出：** 字库偏移记录（可写在 profile 注释或适配笔记中）；发现与官方布局差异时标记为 `modded` profile。

### 3.4 文本脚本交叉（可选 Advance Text）

**目标：** 批量浏览对话编码是否统一使用同一码表。

**未验证步骤概要：**

1. **Advance Text** 加载 ROM，提取脚本或浏览字符串（版本需匹配游戏，**未验证**）。
2. 对比 HMA 中同一句台词的字节序列是否一致。
3. 若 Advance Text 与 HMA 不一致，以 **BizHawk 运行时 RAM 读到的字节** 为最终准绳（见 §3.5）。

### 3.5 BizHawk 运行时验收（本仓库）

**目标：** 确认 `chars.lua` + `memory.lua` 在真机上可读对话。

**未验证步骤概要：**

1. 备份 ROM；用 EmuHawk 加载脚本 [`pokemon.lua`](../pokemon.lua)，配置与 profile 一致的 `POKEMON_ACCESS_NATIVE_OPTS`（`game` / `data`）。
2. 进入游戏内可重复触发的对话场景，观察无障碍是否读出合理文本（乱码 → 优先查 `chars.lua`）。
3. 可选：开启 `POKEMON_ACCESS_VOICE_DEBUG` 或后续计划的 `test_load` 脚本，仅验证加载链无报错。

**产出：** 通过 / 失败及失败场景（地图、菜单、战斗等）。

### 3.6 落盘与校验（本仓库工具）

适配修改 `data/` 或 `profiles/` 后，在仓库根执行（路径按实际调整）：

```text
python tools\profile_validate.py --profile profiles\gen3\emerald\original\<sha1>.toml
python tools\rom_pack_validate.py --data-root data --game emerald --lang en --platform gba
python tools\rom_pack_smoke_test.py --data-root data --game emerald --lang en --platform gba
```

详见 [rom-config-compatibility.md](rom-config-compatibility.md)。**上述 Python 工具已在本项目绿宝石包上跑通过；§3.1～3.5 的外部 GUI 流程仍为未验证。**

---

## 4. 按场景的简表（未验证）

| 场景 | 建议工具 | 主要核对对象 |
|------|----------|----------------|
| 官方美/欧绿宝石，核对现有 `en` 包 | HMA + pret charmap | `chars.lua` 抽样 |
| 汉化 ROM，界面乱码 | HMA + CrystalTile2 | 全新 `chars.lua` + 字库偏移记录 |
| Expansion / RHH 魔改 | HMA（**可能**不完全识别）+ `pokeemerald-expansion` diff | `memory.lua` / profile `[ram]`，见 [pokeemerald-expansion-reference.md](pokeemerald-expansion-reference.md) |
| 仅确认 LZ 精灵/贴图，与文本无关 | NLZ / unLZ | 与无障碍无关，可跳过 |

---

## 5. 限制与风险

- **工具版本 / 界面变更**：CrystalTile、Advance Text 等较老，Win10/11 兼容性**未验证**。
- **ROM 语言与修订**：HMA 明确支持英语 retail；日版、修订卡带可能不适用同一流程（**未验证**）。
- **法律与备份**：仅对你有权使用的 ROM 操作；修改前保留原始备份。
- **自动化边界**：改版工具**不能**替代 `tools/rom_pack_*` 与 BizHawk 运行时测试；未来可考虑从 pret charmap **生成** `chars.lua` 草稿（规划项，见 [rom-reference-sources.md](rom-reference-sources.md)）。

---

## 6. 相关文档

- [rom-reference-sources.md](rom-reference-sources.md) — pret / Expansion 参考源  
- [rom-config-compatibility.md](rom-config-compatibility.md) — `chars.lua` / `memory.lua` 加载契约  
- [rom-profiles-schema.md](rom-profiles-schema.md) — TOML profile 与 `[ram]` 覆盖  
- [development-rules.md](development-rules.md) — 绿宝石优先范围与适配边界  

---

## 7. 文档维护说明

- 若在本地 **完整走通** 某一流程（含工具版本号、ROM SHA1、截图或步骤修正），请在 PR 中更新本节并可将对应段落改为「已验证（注明环境与版本）」。
- 新增工具时保持 **链接 + 用途 + 未验证** 标注，避免与运行时依赖混淆。
