# `src/` — BizHawk 侧核心（迁出层）

本目录放 **与宿主强相关、与具体游戏数据树解耦** 的逻辑；游戏脚本与资源默认在仓库根下的 [`../data/`](../data/)（与 [nuive/pokemon-access](https://github.com/nuive/pokemon-access) 同布局，便于对照与 diff）。

## 模块

| 文件 | 作用 |
|------|------|
| [`data_root.lua`](data_root.lua) | 解析数据根路径：优先 `POKEMON_ACCESS_DATA_PATH`（可指向外部 pokemon-access 克隆），否则使用 `./data/`。由根目录 `pokemon.lua` 在设置 `POKEMON_ACCESS_BUNDLE_ROOT` 后 `loadfile` 调用。 |
| [`rom_pack_loader.lua`](rom_pack_loader.lua) | 按上游 `load_game` / `load_data` 顺序，把 `game/<作品>/<语言>/` 等 **Rom 配置** 加载进独立 `env`（`loadfile(...,"t",env)`），供自研引擎消费，**不**加载 `pokemon.lua` / `gba.lua` 大块引擎。说明见 [docs/rom-config-compatibility.md](../docs/rom-config-compatibility.md)。 |

## 外部 pokemon-access 配置 / 数据路径

在加载脚本前设置（全局或环境变量均可）：

`POKEMON_ACCESS_DATA_PATH = [[D:\path\to\pokemon-access]]`

要求该目录下存在 **`pokemon.lua`**，且其下仍有 **`game/`、`message/`、`sounds/`** 等与上游仓库相同的相对布局。这样可使用 **另一份** pokemon-access 工作副本作为数据与文案来源，而无需把该克隆放进本 bundle。

未设置或路径无效时，自动使用本仓库内的 **`data/`**。

## 后续

自研主循环时，可在此增加 `main.lua`，由启动器改为 `dofile` 新入口；`data_root.lua` 仍可负责解析资源根目录。
