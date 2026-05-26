# M3：绿宝石自动行走闭环

本文说明 M3 自动行走的行为、配置与**手工回归**步骤（官方美/欧绿宝石）。

## 能力摘要

| 能力 | 说明 |
|------|------|
| 网格 BFS | 读取当前地图 `RAM_MAP_LAYOUT` 格数据，尊重 `movement_rules` 障碍/水面/HM |
| 状态机 | `idle` → `walking` ↔ `paused` → `idle` |
| 场景暂停 | 战斗、非大地图回调、对话/部分窗口（`can_auto_walk`）时释放摇杆并播报 |
| 自动继续 | `resume_after_scene` 为 true 时，场景恢复后重规划并继续 |
| 中断 | `F6` 取消、`ESC` 或方向键接管时停止 |
| 卡住 | 连续 N 帧未移动则重规划，超过 `max_replans` 则失败停止 |
| 换图 | 默认 `allow_map_change=false` 时切图即停止 |

实现：[`src/auto_walk.lua`](../src/auto_walk.lua)  
ROM 侧：[`data/game/common/rse.lua`](../data/game/common/rse.lua) 中 `can_auto_walk()`。

## 从地图列表设目标（推荐）

1. **J / L** 切换到目标（传送点、路牌、NPC 等）。  
2. **K** 确认当前项（可选，听名称与方向）。  
3. **Shift+K** — 把当前项坐标设为自动行走目标（会播报「已设自动行走目标 …」）。  
4. **F6** — 开始自动行走。

无坐标的项（部分地图连接）不能设为行走目标。

## 配置

也可在启动前手写目标（任选其一）：

```lua
POKEMON_ACCESS_NATIVE_OPTS = {
  game = "emerald",
  data = "en",
  autowalk = {
    target = { x = 10, y = 8 },
    start_key = "F6",
    status_key = "O",
    stuck_threshold = 20,
    max_replans = 4,
    allow_map_change = false,
    pause_on_scene = true,
    resume_after_scene = true,
    capabilities = { surf = false },
  },
}
```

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

1. **未设目标**：按 `P` → 应语音提示如何配置目标。  
2. **设目标且可达**：按 `P` → 应播报目标坐标并开始移动；到达后播报「已到达」。  
3. **按 `O`**：播报状态（进行中 / 已暂停 / 未运行、坐标、剩余步数）。  
4. **对话**：与 NPC 说话 → 应暂停；关对话 → 应「自动行走继续」（若仍在同图且路径存在）。  
5. **战斗**：遇敌 → 暂停；战斗结束回到大地图 → 继续或需再次满足路径（视位置而定）。  
6. **开菜单**：Start 菜单 → 暂停；关闭 → 继续。  
7. **方向键**：行走中按方向键 → 完全停止（非暂停）。  
8. **ESC**：行走中 → 停止。  
9. **卡住**：对障碍物持续顶墙 → 应重规划播报，超限后停止。

## 已知限制（M3 范围外）

- 无 A* / 避草（规划为 M5）。  
- 无跨地图 warp 串联。  
- 复杂室内、电梯、滑冰等地形可能需后续 behavior 表扩展。  
- `can_auto_walk` 依赖 `handle_fake_textbox`，对部分窗口可能漏检或误检。

## 相关文档

- [development-rules.md](development-rules.md) — M3 验收条目  
- [architecture.md](architecture.md) — 引擎总览  
