# 星缘 · Godot 4.7.X 版

本目录 `Xingyuan/` 是把同项目 PyGame 版本（`../galgame/`）用 **Godot 4.7.X + GDScript** 重写后的可运行工程。原文件夹与原始文件全部保留；Godot 版只新增/改造本目录内文件，不删除 PyGame 源码、美术或文档。

## 1. 打开方式

**最简单：双击项目根目录的 启动星缘.bat，游戏窗口会直接弹出。** 项目已随附 Godot 4.7.2 引擎，无需另行安装。

1. 双击 C:\Files\XingyuanProject\启动星缘.bat（图形版，推荐）；排错用 启动星缘_调试.bat（带控制台日志）。
2. 或手动启动：Godot 4.7.2 可执行文件已随项目放在 ../tools/Godot4.7.2/Godot_v4.7.2-stable_win64.exe；Godot 项目管理器 → Import → 选择 Xingyuan/project.godot → 按 F5 运行。
3. 命令行运行：
   - 图形：`& "..\tools\Godot4.7.2\Godot_v4.7.2-stable_win64.exe" --path "C:\Files\XingyuanProject\Xingyuan"`
   - 控制台（带日志）：`& "..\tools\Godot4.7.2\Godot_v4.7.2-stable_win64_console.exe" --path "C:\Files\XingyuanProject\Xingyuan"`
   - 链路自检：在上述命令后加 `--smoke`（场景启动后自动执行 run_smoke_test()，通过打印 [SMOKE] RESULT: PASS，失败退出码 1）。

> 已在本机用 Godot 4.7.2-stable 完成编译与运行验证：8 个 autoload 与全部脚本编译通过，主场景正常渲染，序章与开发面板无运行时报错。引擎路径 ../tools/Godot4.7.2/。

## 2. 目录结构（保留原文件夹）

```
Xingyuan/
├── project.godot                 # Godot 4.7 工程配置（autoload / 窗口 / 渲染）
├── assets/                       # 字体与图片资源（原样保留）
│   ├── fonts/simkai.ttf
│   └── images/                   # 背景、角色、装饰素材（含 campus_pixel.png 像素风地图）
├── autoload/                     # 全局单例（机制层，零剧情硬编码）
│   ├── GameState.gd              # 唯一真相源：属性/好感/信任/状态/flag/背包/章节 + data/*.json 装载
│   ├── TimeManager.gd            # 双时钟：现实 tick 与游戏分钟/时段/日期严格分离
│   ├── DialogueManager.gd        # 事件台词播放器（data/dialogues/*.json 的 lines/on_end）
│   ├── StatusEffectManager.gd    # 状态计时与时段结算（tired/headache/drowsy）
│   ├── EventManager.gd           # 场景/时段/状态/对话结束四时机扫描 events.json
│   ├── SaveManager.gd            # 存档（JSON）
│   ├── StoryManager.gd           # data/game 剧情图运行时（章节/节点/选项/动作）
│   └── MapManager.gd             # data/game/maps 地图运行时（碰撞/装饰/触发器/动作分发）
├── data/                         # 全部数据文件（剧情、地图、角色、状态、事件…）
│   ├── game/                     # 新增：Godot 版剧情图与地图（registry/chapters/dialogues/maps/map_config）
│   ├── dialogues/xingqi_common.json
│   ├── docs/godot-migration-plan.md
│   └── *.json                    # characters/events/items/routes/status_effects/ui_text/...
├── scenes/
│   ├── campus/CampusScene.tscn   # 主场景
│   ├── campus/CampusScene.gd     # 数据驱动校园：地图构建、移动、触发器、剧情队列、自检
│   ├── modules/RouteModule.gd
│   └── ui/
│       ├── DialogueBox.gd        # 对话 UI：台词、选项按钮、数字键 1-9、空格推进
│       ├── DebugPanel.gd         # 前端开发工具面板（F9）
│       ├── MapEditor.gd          # 前端地图编辑器：F8 显隐 / 1-2 模式 / 拖拽画框 / 右键删除
│       └── StatusBook.gd         # 状态书（B）
└── README.md                     # 本文件
```

`../galgame/`（PyGame 原版）、`../docs/` 均未改动。

## 3. 玩法与操作

| 操作 | 按键 |
|---|---|
| 移动 | A/D/W/S 或方向键 |
| 疾跑（消耗 stamina，持续 30 秒施加 tired） | Shift |
| 状态书 | B |
| 开发工具面板 | F9 |
| 对话推进 | 空格 / 鼠标 |
| 对话选项 | 数字键 1-9 或点击按钮 |

启动流程：加载 `data/game/registry.json` → 进入 `campus_main` → 自动播放序章 `prologue` → 序章结束按 `next: map:campus_main` 回到校园 → 走到触发器区域（淡蓝色框）触发 `greeting_gate`、`librarian_talk` 等章节；教室内带 tired 状态会由 `EventManager` 按好感档位播放星琪台词。

## 4. 数据驱动约定

- **章节**：`data/game/chapters/*.json`，字段 `id / title / start_node / next / return_to / nodes`；节点含 `speaker / text / portrait / next / options / on_enter`。`options` 为 `{text, next, effects}`，`effects` 支持 `stat/flag/add_affection/...`，由 `StoryManager._apply_effects()` 分发到 `GameState`。
- **地图**：`data/game/maps/*.json`，字段 `world_size / spawn / background_color / background_rects / decorations / collision_boxes / buildings / triggers`。触发器 `rect + repeatable + actions`，动作类型支持 `chapter/dialogue/map/minigame/spawn/trigger_active/...`，由 `MapManager.apply_actions()` → `CampusScene._on_map_action()` 执行。
- **事件**：`data/events.json` 的条件与变体解析在 `EventManager.gd`，台词体在 `data/dialogues/*.json`。
- **属性/角色/状态**：`data/characters.json`、`data/status_effects.json`、`data/items.json`、`data/routes.json`、`data/ui_text.json` 等，由 `GameState.load_all_data()` 读取。

新增剧情/地图时只需添加 JSON 并在 `registry.json` 登记，`StoryManager` / `MapManager` 会在下次启动（或 F9 面板“重载剧情/地图数据”）自动加载。

## 5. 前端开发工具（已优化）

`scenes/ui/DebugPanel.gd`（F9 开关）提供：

- 实时遥测：FPS、渲染方式、内存、Godot 版本、日期/时段/时钟、速率、当前场景/形态、IQ、状态列表；**新增**：当前剧情 ID/节点/选项数、当前地图 ID/触发器数。
- 快捷操作：状态施加/移除、好感/信任/IQ 调整、场景与形态切换、时间控制、存档/读档/重置运行时、运行链路自检。
- **新增**：剧情快捷入口（序章、greeting_gate、librarian_talk、council_talk、researcher_talk、start_class_selfintroduce、greeting 对话）、四张地图直达、剧情/地图数据热重载。
- 所有写操作仍走公开接口（GameState/TimeManager/StatusEffectManager/StoryManager/MapManager），不在工具层复制规则。

## 6. PyGame → Godot 映射

| PyGame 概念 | Godot 4.7 实现 |
|---|---|
| `pygame.init()` + 主循环 | Godot 引擎主循环 + `_process`/`_physics_process` |
| `pygame.display` / Surface | `project.godot` 窗口配置 + Viewport / Control / ColorRect |
| 状态字典 / 全局变量 | autoload 单例（GameState 等） |
| 对话数据 JSON | `StoryManager` 节点图 + `DialogueBox` UI + `DialogueManager` 事件台词 |
| 事件循环 / 输入 | `_input` / `_unhandled_input` + InputMap（运行时由 GameState 注册） |
| 调试 HUD | `DebugPanel.gd`（F9） |

## 7. 已知边界

- 7 个小游戏（`catch/dodge/bird/chase/memory/quiz/battle`）在 `registry.json` 中已登记配置，运行时遇到 `minigame` 动作会显示“占位，待接入”；本次优先打通主世界/剧情/事件链路。
- 背景现已接入：`CampusScene._rebuild_map_visuals()` 优先读取地图 `background_image`，缺省用 `assets/images/YYDS.png` 铺底（纯色兜底）。立绘仍用 `portrait` 字段占位。
- 原 `.godot3_backup/`、`_recovered_gd/` 与根目录 `_*` 脚本均为迁移过程备份/工具文件，保留未删。

## 8. 更新记录

- 2026-12-11：完成 Godot 4.7 工程骨架、8 个 autoload、数据驱动校园主场景、序章/章节/触发器链路、事件台词链路、F9 开发工具增强、本 README。
- 2026-12-11（运行验证）：随项目内置 Godot 4.7.2-stable 引擎；修复 GDScript 编译错误（Variant 推断、缩进、RouteModule 残留、DebugPanel API）；修复章节路径重复拼接；加入校园俯视背景图；调试面板默认隐藏、F9 映射；新增 启动星缘.bat / 启动星缘_调试.bat。
- 2026-12-11（收尾修复）：修正 --smoke 自检说明中 run_smoke_test() 被换行符吞掉首字母的文档错误（实际函数与自检均已验证 PASS）；将 galgame/ 原版自带的 38 个 __pycache__/*.pyc 编译缓存从版本控制移除（物理文件保留，.gitignore 新增 __pycache__/ 与 *.py[cod]）。

> 说明：Godot 4.7.2 引擎二进制体积较大，未纳入 Git 仓库。若从 GitHub clone 后 tools/Godot4.7.2/ 不存在，请从 https://godotengine.org/download 下载 Godot 4.7.2 Windows 64 位，把 Godot_v4.7.2-stable_win64.exe 与 _console.exe 放到该目录；或直接用系统已安装的 Godot 打开 Xingyuan/project.godot 按 F5。当前工作区已内置引擎，双击 bat 即可运行。


## 9. 2026-12-12 更新补充

- 存档/读档按钮接入 F9 面板。
- 角色对话立绘（缺失回退 player.jpg）。
- 玩家 Sprite2D + 平滑相机（消除抖动）。
- 像素风地图 campus_pixel.png 与 tools/map_pixelize.py。
- F8 地图编辑器（触发器/碰撞箱前端编辑，差分保存）。
- --smoke 自检 PASS。
