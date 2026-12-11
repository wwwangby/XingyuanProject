# 星缘 · XINGYUAN（Galgame 重构版）

基于 **Pygame** 的“**地图冒险 + 对话章节**”Galgame 框架。不是传统一路按键就能通关的文字游戏：
你需要操控主角在校园/建筑/分场景中走动、与 NPC 互动、进入教室、解锁触发器、挑战小游戏；只有切到对话模块时才呈现传统 Galgame 立绘+文字界面。

---

## 一、启动与运行

```bash
# 安装依赖
pip install pygame

# 启动游戏
python main.py

# 跳过开场动画（调试用）
python main.py --skip-opening

# 指定外部内容包（可把 data/ 拆包出去独立发行）
python main.py --content path/to/content_pack
```

### 自检命令

```bash
# 编译检查全部 Python 文件
python -m compileall .

# 若已安装 pytest，运行自动化测试
pytest -q
```

---

## 二、整体架构（主程序 + 多个独立模块）

```
main.py                   # 主程序总调度：开场 → 标题 → 读档/序章/地图
├── identifier.py         # 公开/内部/文件标识符协议与解析
├── settings.py           # 全局常量（尺寸、TILE 单位、默认数值、按钮）
├── registry.py           # 资源注册表（图片/音频的 file_id → 绝对路径，懒加载）
├── content_manager.py    # registry.json 加载、地图/章节 JSON 加载、资源解析
├── player_stats.py       # 玩家数值（HP/WISDOM/CHARISMA/STAMINA…可扩展）
├── game_state.py         # 实时信息快照：数值、坐标、触发位、flags、进度
├── save_manager.py       # 存档槽管理 + 最新档 + 设置持久化/玩家档案清理
├── action_runner.py      # 统一副作用执行：chapter/map/minigame/stat/spawn/flag/score…
├── ui_theme.py           # 主题绘制（面板、按钮、数值面板、场景层级条、选项卡…）
├── map_runtime.py        # 地图运行时：玩家居中相机、碰撞箱、触发器碰撞
├── sprites/              # 玩家、鸟和触发器精灵
│   ├── player.py
│   ├── bird.py
│   └── trigger.py
├── scenes/               # 各个独立场景模块
│   ├── base_scene.py         公共基类（事件/更新/绘制/切场景）
│   ├── overlays.py           开场动画 / 标题 / 存档 / 读档 / 设置
│   ├── explore_scene.py      地图冒险模块（核心）
│   ├── dialogue_scene.py     对话/章节模块（核心）
│   ├── classroom_scene.py    建筑内部/教室场景
│   └── minigame_scene.py     小游戏模块（接物、躲避、记忆、问答、弹幕战…）
├── data/                   # 默认内容包
│   ├── registry.json         地图、章节、小游戏注册表
│   ├── map_config.json       老版地图兼容配置
│   ├── dialog.json           老版对话兼容配置
│   ├── events.json           事件配置
│   ├── maps/                 地图 JSON
│   ├── chapters/             章节 JSON
│   ├── dialogues/            对话 JSON
│   └── assets/               背景、立绘、CG、地图和音频资源
├── user/                   # 本地用户数据
│   ├── settings.json         音量、文字速度等全局设置
│   └── saves/                玩家存档（启动时会清空进度）
└── tests/                  # 自动化测试
    └── test_classroom_exit.py
```

### 模块之间的跳转

所有场景都通过 `BaseScene.switch_to(name, **kwargs)` 切换。`main.py` 的
`Game._make_scene` 负责实例化。允许跨模块直接唤起公开标识符：
`chapter:xxx`、`map:xxx`、`minigame:xxx` 都可以从任何 action/trigger 发起。

---

## 三、三大标识符协议（全局统一，跨模块通用）

### 1. PublicID（公开标识符）
`category:name` 形式，用于**跨模块跳转**。
- `chapter:prologue`
- `map:campus_main`
- `minigame:catch`

解析与构造在 [identifier.py](identifier.py)。

### 2. InternalID（内部标识符）
仅在一个 JSON 文件内部有效，比如章节里的 `n1 / choice / n5a`。

### 3. FileID（文件标识符）
`type/相对路径（无扩展名）` 形式，指向具体资源文件，或在 `registry.json` 中注册后映射到绝对路径：
- `bg/school_gate` → `assets/backgrounds/school_gate.png|jpg`
- `sprite/hero_default` → `assets/sprites/hero_default.png`
- `bgm/main_theme` → `assets/bgm/main_theme.mp3|ogg|wav`
- `cg/open01` → `assets/cg/open01.png`

`ContentManager` 会按后缀顺序尝试加载；**缺失时使用占位色块**，保证游戏仍能跑通，方便内容先写完再补美术。

---

## 四、数据协议（后期可硬编码封装，预留扩展点）

### 4.1 registry.json（全局注册目录）
```jsonc
{
  "maps":      [ { "id": "campus_main",      "file": "maps/campus_main.json"       } ],
  "chapters":  [ { "id": "prologue",         "file": "chapters/prologue.json",
                   "next": "map:campus_main", "start_map": "campus_main",
                   "return_to": "map"          } ],
  "minigames": [ { "id": "catch",            "config": { "target_score": 30 }    } ]
}
```

### 4.2 地图 JSON（`data/maps/*.json`）
```jsonc
{
  "id": "campus_main",
  "name": "星缘学院 · 主校园",
  "layer": "校园 · 主地图 · 第一层",   // 左上角场景层级小字
  "world_size": [2400, 1600],           // 世界坐标宽高（像素）
  "spawn":      [600, 900],             // 初始出生点 [x, y]
  "background_color": [50, 150, 50],    // 没有底图时的纯色
  "background_rects": [],               // 装饰色块（模拟道路/花圃）
  "decorations":     [],                // 圆形/矩形装饰
  "collision_boxes": [],                // 世界空间矩形碰撞箱 [x,y,w,h]
  "buildings":       [],                // 建筑群（用于程序化生成墙体/入口）
  "triggers": [
    {
      "id": "trig_greeting_gate",
      "rect": [600, 160, 80, 60],
      "label": "热心志愿者",
      "active": true,                   // true=活动显示；false=冻结隐藏
      "repeatable": false,              // 一次性 or 可反复
      "actions": [
        { "type": "chapter",     "id": "chapter:greeting_gate" },
        { "type": "mark_triggered","id": "trig_greeting_gate" }
      ]
    }
  ]
}
```

#### 动作类型（actions / effects / on_enter）
所有动作由 [action_runner.py](action_runner.py) 统一执行：

| type | 作用 | 字段 |
|------|------|------|
| `chapter`         | 打开对话章节 | `id` = chapter:xxx |
| `map`             | 切到地图     | `id` = map:xxx |
| `minigame`        | 打开小游戏   | `id` = minigame:xxx |
| `return_map`      | 返回父地图（若在分场景） | — |
| `spawn`           | 设置下一帧玩家出生点（切换地图后） | `value`=[x,y] |
| `move`            | 就地传送（不切地图） | `value`=[x,y] |
| `stat`            | 改玩家数值  | `op`=set/add/mul, `stat`, `value` |
| `stats_enable`    | 打开数值面板（画面右上角 C 键开关） | — |
| `flag`            | 写分支 flag | `key`, `value` |
| `score`           | 累计进度分  | `id`, `value` |
| `trigger_set`     | 设置触发器活动/冻结 | `id`, `active` |
| `mark_triggered`  | 标记触发器为已触发（默认冻结） | `id` |
| `scene_title` / `scene_end` | 切到标题 / 退出游戏 | — |

### 4.3 章节 JSON（`data/chapters/*.json`）
```jsonc
{
  "id": "prologue",
  "title": "序章 · 相遇的校园",
  "start_node": "n1",
  "next": "map:campus_main",     // 章节结束后 next_scene；null=回之前的地图
  "return_to": "map",
  "nodes": {
    "n1": {
      "speaker": "旁白",
      "portrait": null,          // FileID；不写=不变
      "background": "bg/school_gate",
      "bgm": null,
      "cg":  null,               // 若填 cg: FileID，则停用立绘
      "text": "春日的午后……",
      "next": "n2",
      "on_enter": [ { "type": "stats_enable" }, { "type": "stat", "op": "set", "stat": "hp", "value": 100 } ]
    },
    "choice": {
      "speaker": "旁白",
      "text": "你要怎么回应……？",
      "options": [
        { "text": "坚持自己搬……", "next": "n5a",
          "effects": [ { "type": "stat", "op": "add", "stat": "wisdom", "value": 3 },
                      { "type": "flag", "key": "prologue_route", "value": "independent" } ] },
        { "text": "开心接受帮助……", "next": "n5b",
          "effects": [ { "type": "stat", "op": "add", "stat": "charisma", "value": 3 },
                      { "type": "flag", "key": "prologue_route", "value": "friendly" } ] }
      ]
    },
    "n7": { "speaker": "我", "portrait": "sprite/hero_default",
            "text": "（这一定会是一段全新的故事。）", "next": null }
  }
}
```

- `next: null` 的节点即为章节结尾；若节点在选项里且 `next: null`，等同于跳过整章。
- `cg` 有值时隐藏立绘；切换 `background` / `portrait` / `bgm` 不写表示“不变”。

---

## 五、游戏档案包含内容

实时信息（`game_state.snapshot_realtime()`）：
```
current_scene
current_map_id, current_chapter_id, current_minigame_id
parent_map_id
position:   { 地图id: [x,y] }
stats:      PlayerStats.export_dict()
stats_enabled
triggers:   { 地图id: { 触发id: { active, triggered, cooldown } } }
chapter_progress: { 章节id: { last_node_id, last_choice_index } }
flags:      {}
score
entered_buildings: []
```

存档信息（slot JSON 及 `latest.json`）：
```jsonc
{
  "summary": "map · campus_main",  // 读档界面显示摘要
  "timestamp": 1700000000,
  "realtime": { /* 上面的实时信息快照 */ },
  "progress": { "chapter": {...}, "flags": {...} }
}
```

存档槽：`user/saves/slot_1.json`…`slot_10.json`；最新档：`user/saves/latest.json`；设置：`user/settings.json`。

当前启动策略：每次打开游戏时，`main.py` 会调用 `SaveManager.clear_player_profile()`，清空 `user/saves/` 中的最新档和所有槽位存档，因此标题页始终从新游戏开始；全局设置文件会保留。

---

## 六、操作与按键

### 标题/读档/设置
- **标题：按任意键** → 进入新游戏的 `chapter:prologue`
- **读档按钮** → 在本次运行中读取手动存档；重新打开游戏前会清空进度档案
- 右侧按钮：新游戏 / 读档 / 设置 / 退出

### 地图冒险（ExploreScene）
| 操作 | 按键 |
|------|------|
| 移动 | W A S D / 方向键 |
| 交互（触发器） | F / Enter / Space |
| 数值面板开关 | C |
| ESC 行为 | 分场景→回父地图；主地图→回到标题 |
| 底部按钮 | 存档（存档并退回标题）/ 读档 / 设置 |

地图 HUD 会显示游戏时间，新游戏从 08:00 开始。游戏内每经过 1 小时对应现实 1 分钟，24 小时为现实 24 分钟；时间只在地图探索和室内场景中推进，对话、小游戏、标题及菜单期间暂停。地图的色调随时间平滑变化，呈现清晨、白天、黄昏和夜间效果。游戏时间会写入存档。

### 对话章节（DialogueScene）
| 操作 | 按键 / 按钮 |
|------|-------------|
| 下一句 | 鼠标左键 / Space / Enter / ▶下一个 |
| 上一句（可回退） | P 键 / ⏮上一个 |
| 选项 | 鼠标点击；或 ←/→/↑/↓ 切换，Space 确认；或 顶栏 ◀选项 ▶选项 |
| 自动播放 | A 键 / AUTO |
| 快进（跳过已读） | F 键 / FF |
| 跳过（整章跳过，若无已读缓存则整章节快速播放） | ESC 键 / SKIP |
| 暂停/播放 | ⏯按钮 |
| 数值面板 | C |
| 底部按钮 | 存档 / 读档 / 播放 / 上一个 / AUTO / FF / 下一个选项 / 上一个选项 / SKIP / 设置 |

### 小游戏（MinigameScene）
- 接物：方向键移动主角接星星
- 躲避：方向键移动主角避开坠落物
- 飞鸟：控制小鸟穿过管道
- 追鸟：移动主角追上逃跑的飞鸟
- 数字记忆：记住并输入逐渐变长的数字
- 星缘问答：回答校园知识选择题
- 弹幕战：鼠标左键攻击深渊魔像，WASD/方向键走位躲避两阶段弹幕；敌人拥有长血条，需要持续攻击
- 失败后自动返回上一地图/章节

---

## 七、坐标系与单位

- 世界坐标单位 = **1 像素**（世界坐标无上限；地图 `world_size` 给出边界）
- 编辑器对齐单位 = `settings.TILE = 32`（前端编辑器可按此栅格画碰撞箱/触发器）
- 相机：**玩家居中不动，世界反向滚动**（`CAMERA_PLAYER_CENTER=True`）
- 边界限制：玩家被限制在 `world_size` 之内；同时不能穿过所有 `collision_boxes`

---

## 八、前端编辑工具（config_editor.py）

与协议同步：
1. 支持直接读取任意底图（作为编辑背景）
2. 在图上用鼠标绘制**碰撞箱** / **触发器**，双击可修改 `id`、`label`、`actions`
3. 可切换地图列表、载入已有地图 JSON、保存时输出到 `data/maps/`
4. 保存同时把 `registry.json` 补齐（如果 map id 没注册则自动插入）

启动：
```bash
python config_editor.py [map_id_or_json_path]
```

编辑器也保留了老版 `map_config.json` 生成兼容，所以 `campus_main.json` 的新地图和老的 `map_config.py` 都能同时被游戏端识别（`ContentManager._upgrade_old_map_to_protocol`）。

---

## 九、扩展指南

### 新增一个地图
1. 复制 `data/maps/campus_main.json` 改一份，填 `id / layer / world_size / spawn / collision_boxes / triggers`
2. 在 `data/registry.json` 的 `maps` 列表里加一行 `{ "id": "xxx", "file": "maps/xxx.json" }`
3. 在任何触发器里加 `{ "type": "map", "id": "map:xxx" }` 即可跳转

### 新增一个章节
1. 在 `data/chapters/xxx.json` 写章节（含 `start_node`、`nodes`、`options`、`effects`、`on_enter`）
2. 在 `registry.json` 的 `chapters` 列表加一行 `{ "id": "xxx", "file": "chapters/xxx.json" }`
3. 触发器里 `{ "type": "chapter", "id": "chapter:xxx" }` 即可唤起；或在章节 `next` 字段里写 `map:xxx` 无缝切回。

### 新增一种 action 副作用
1. 在 [action_runner.py](action_runner.py) 的 `_ACTIONS` 添加 `_act_xxx` 方法
2. 它会被 触发器 / 选项 effects / 节点 on_enter / 存档恢复后统一调用。

### 新增一个数值
1. 在 `settings.py` 的 `DEFAULT_STATS` 增加条目 `STAT_NAME: {icon, initial, min, max, label}`
2. `ui_theme.draw_stats_panel` 会自动渲染；`action_runner.stat` 可直接 `op`=set/add/mul。

---

## 十、示例剧情管线（当前默认）

1. 开场动画（厂牌 + 游玩提示 渐显→渐隐）
2. 标题 → 任意键进入 `chapter:prologue`（序章）
3. 序章结束自动进入 `map:campus_main`（主校园）
4. 在主校园里：
   - 走到**身份牌** → 开启数值面板
   - 走到**热心志愿者** → `chapter:greeting_gate`
   - 走到**主教学楼入口** → `map:main_building`（楼内走廊） → 触发图书管理员 / 学生会成员对话
   - 走到**实验楼入口** → `map:science_building` → 研究员对话
  - 走到**星光接物/星尘躲避** → 小游戏 `minigame:catch` / `minigame:dodge`，胜利加数值
  - 走到**深渊魔像 · 弹幕战** → 小游戏 `minigame:battle`，左键攻击并躲避强化弹幕
5. 底部按钮 → 存档 / 读档 / 设置；当前版本每次重新打开游戏都会清空玩家进度并开始新游戏。

---

## 十一、文件索引

| 文件 | 作用 |
|------|------|
| [main.py](main.py) | 游戏主程序与总调度 |
| [identifier.py](identifier.py) | PublicID/InternalID/FileID 协议 |
| [settings.py](settings.py) | 尺寸、颜色、TILE、默认数值、按钮 |
| [registry.py](registry.py) | 资源 FileID 注册表 |
| [content_manager.py](content_manager.py) | 内容加载器 + registry.json 解析 + 老版本兼容升级 |
| [player_stats.py](player_stats.py) | 玩家数值类 |
| [game_state.py](game_state.py) | 实时状态快照与保存 |
| [save_manager.py](save_manager.py) | 存档槽 + 最新档 + 设置持久化 |
| [action_runner.py](action_runner.py) | 统一副作用执行 |
| [ui_theme.py](ui_theme.py) | UI 主题函数库 |
| [map_runtime.py](map_runtime.py) | 地图运行时（相机/碰撞/触发器） |
| [scenes/overlays.py](scenes/overlays.py) | 开场/标题/存档/读档/设置 overlay |
| [scenes/explore_scene.py](scenes/explore_scene.py) | 地图冒险模块 |
| [scenes/dialogue_scene.py](scenes/dialogue_scene.py) | 对话模块 |
| [scenes/minigame_scene.py](scenes/minigame_scene.py) | 小游戏模块 |
| [config_editor.py](config_editor.py) | 基于底图的地图与对话前端编辑器 |
| [data/registry.json](data/registry.json) | 公开标识符注册表 |
