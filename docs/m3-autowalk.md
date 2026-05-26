# M3：绿宝石自动行走闭环

本文说明 M3 自动行走的行为、配置与**手工回归**步骤（官方美/欧绿宝石）。

## 能力摘要

| 能力 | 说明 |
|------|------|
| 网格 BFS | 读取 `RAM_MAP_LAYOUT` + [`path_grid`](../src/path_grid.lua) 危险格遮罩（传送点、楼梯/洞地砖、NPC 占格） |
| NPC 策略 | **G** = 绕行 NPC；**Shift+G** = 允许经过 NPC 格（可能进战斗，仍避开楼梯/传送点） |
| 状态机 | `idle` → `walking` ↔ `paused` → `idle` |
| 场景暂停 | 战斗、非大地图回调、对话/部分窗口（`can_auto_walk`）时释放摇杆并播报 |
| 自动继续 | `resume_after_scene` 为 true 时，场景恢复后重规划并继续 |
| 中断 | **G** 取消、`ESC` 或方向键接管时停止 |
| 卡住 | 连续 N 帧未移动则重规划，超过 `max_replans` 则失败停止 |
| 换图 | 默认 `allow_map_change=false` 时切图即停止 |

实现：[`src/auto_walk.lua`](../src/auto_walk.lua)、[`src/path_grid.lua`](../src/path_grid.lua)、[`src/emerald_field.lua`](../src/emerald_field.lua)  
ROM 侧：[`data/game/common/rse.lua`](../data/game/common/rse.lua) 中 `can_auto_walk()`、`WARP_TILES` / `HOLE_TILES`。

**P 键路径播报**与 **G 自动行走**共用同一套 `path_grid` 规划（默认均绕行 NPC）。

> **勿用 F6**：BizHawk 默认 **F6 = 读档槽 6**（Shift+F6 = 存档槽 6）。自动行走默认键为 **G**（`autowalk.start_key` 可改）。

## 从地图列表设目标（推荐）

1. 站在**户外大地图**（室内/菜单会提示 not on map）。  
2. **J / L** 切换到目标（传送点、路牌、NPC 等）。  
3. **K** 确认当前项（可选，听名称与方向）。  
4. 任选其一设目标并行走：  
   - **Shift+K** — 固定为自动行走目标，再按 **G**（绕行）或 **Shift+G**（允许经 NPC）；  
   - 或直接 **G** / **Shift+G** — 当前列表项有坐标时用作目标。  

无坐标的项（部分地图连接）不能行走。

### 绕开楼梯 / 传送点（示例）

正上方是楼梯、目标是「上 1、左 3」的时钟时：**G** 应横向绕开楼梯格，不会先走上 1 触发下楼。若绕行无解，会提示尝试 **Shift+G**（仅放宽 NPC，仍不踩楼梯）。

## 配置

也可在启动前手写目标（任选其一）：

```lua
POKEMON_ACCESS_NATIVE_OPTS = {
  game = "emerald",
  data = "en",
  autowalk = {
    target = { x = 10, y = 8 },
    start_key = "G",
    status_key = "O",
    stuck_threshold = 20,
    max_replans = 4,
    allow_map_change = false,
    pause_on_scene = true,
    resume_after_scene = true,
    capabilities = { surf = false },
    npc_policy = "avoid",
  },
}
```

`npc_policy`：`avoid`（默认）| `allow_battle`（与 Shift+G 等效，仍避开传送点/楼梯）。

或环境变量 / 全局：

```text
POKEMON_ACCESS_AUTO_WALK_TARGET=10,8
```

## 启动方式

### 一键（推荐）

从仓库根目录的 BizHawk 与 ROM（已 gitignore）：

```text
pokemon-access-bizhawk\tools\run_emerald.bat
```

### 仅验证加载（无死循环）

```text
pokemon-access-bizhawk\tools\run_test_load.bat
```

控制台应出现 `[test_load] PASS profile + auto_walk module loaded`。

## 手工回归清单（官方绿宝石）

在**户外可自由走动**的存档中测试：

1. **未设目标**：在无坐标项上按 **G** → 应提示 Shift+K / 选带坐标项 / 配置 target。  
2. **Shift+K + G**：设目标并开始移动；到达后播报「已到达」。  
3. **仅 G**：在带坐标项上不按 Shift+K，直接 **G** → 应使用列表项坐标并开始。  
4. **按 O**：播报状态（进行中 / 已暂停 / 未运行、坐标、剩余步数）。  
5. **对话**：与 NPC 说话 → 应暂停；关对话 → 应「自动行走继续」（若仍在同图且路径存在）。  
6. **战斗**：遇敌 → 暂停；战斗结束回到大地图 → 继续或需再次满足路径（视位置而定）。  
7. **开菜单**：Start 菜单 → 暂停；关闭 → 继续。  
8. **方向键**：行走中按方向键 → 完全停止（非暂停）。  
9. **ESC**：行走中 → 停止。  
10. **卡住**：对障碍物持续顶墙 → 应重规划播报，超限后停止。  
11. **F6 不冲突**：按 F6 应仅触发 BizHawk 读档。  
12. **楼梯绕路**：头顶有楼梯、目标在侧方时，**G** 不踩楼梯；**P** 播报方向与 **G** 路径一致。  
13. **Shift+G**：NPC 挡路时 **G** 无解 → **Shift+G** 可走出；遇敌暂停/战后继续仍正常。

## 互动点识别（当前能力）

| 类型 | 列表（J/K/L） | 规划避让 |
|------|---------------|----------|
| 传送点 / 楼梯 warp | `type=warp`，`hazard=step_trigger` | 是（除起点/终点） |
| 洞 / 楼梯地砖 | `WARP_TILES` / `HOLE_TILES` | 是（除终点格） |
| NPC 占格 | `type=object`，`hazard=occupies_tile` | **G** 是；**Shift+G** 否 |
| 路牌 signpost | `hazard=interact_adjacent` | 不踩路牌格（需到邻格按 A，脚本不按 A） |
| 训练师视线遇敌 | 不显示 | **未实现**（M5） |
| 道馆机关（旋转门等） | 部分仅在 `rse.lua` 钩子 | **未接入** native 列表/遮罩（M5） |

## 已知限制（M3 范围外）

- 无 A* / 避草 / 跳崖墙判定完整移植（规划为 M5）。  
- 无跨地图 warp 串联。  
- 训练师**视线**不能保证避开，仅可绕行其占格或接受战斗（Shift+G）。  
- 复杂室内、电梯、滑冰等地形可能需后续 behavior 表扩展。  
- `can_auto_walk` 依赖 `handle_fake_textbox`，对部分窗口可能漏检或误检。

## 相关文档

- [development-rules.md](development-rules.md) — M3 验收条目  
- [architecture.md](architecture.md) — 引擎总览  
