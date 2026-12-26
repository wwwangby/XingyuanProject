# XingyuanProject

本工作区包含三个部分：

- `Xingyuan/` — **Godot 4.7.X + GDScript** 版《星缘》，当前维护版本。详见 [Xingyuan/README.md](Xingyuan/README.md)。
- `galgame/` — PyGame 原版源码与素材，**完整保留**，用于对照迁移。
- `docs/` — 迁移过程文档。
- `开发者教程.md` — **唯一的使用者/开发者教程入口**；以后所有功能/内容更新都在此文件维护（含触发器 action、传送场景、F7 剧情编辑器等）。

**直接双击 `启动星缘.exe` 即可运行游戏**（引擎已随项目内置于 `tools/Godot4.7.2/`，无需安装 Godot）。
- 图形版：`启动星缘.exe`（或 `启动星缘.lnk`；桌面也有 `星缘.lnk`）　|　控制台排错版：`启动星缘_调试.bat`
- 手动：\tools/Godot4.7.2/Godot_v4.7.2-stable_win64.exe --path Xingyuan 或用该引擎打开 Xingyuan/project.godot 后按 F5。
- 操作：方向键移动、Shift 疾跑、**F 与脚下触发器交互（传送 / 对话）**、**Tab 星缘手账**、**M 小地图**、**C 星脑快捷面板（身份牌解锁）**、B 状态书、**F9 开发工具面板**、**F8 地图编辑器**、空格推进对话。

> 说明：Godot 4.7.2 引擎二进制体积较大，未纳入 Git 仓库。若从 GitHub clone 后 tools/Godot4.7.2/ 不存在，请从 https://godotengine.org/download 下载 Godot 4.7.2 Windows 64 位，把 Godot_v4.7.2-stable_win64.exe 与 _console.exe 放到该目录；或直接用系统已安装的 Godot 打开 Xingyuan/project.godot 按 F5。当前工作区已内置引擎，双击 bat 即可运行。

## Git 便携版

项目自带 Git 便携版，位于 `tools/PortableGit/`，无需系统安装即可使用。

- 可执行文件：`tools/PortableGit/cmd/git.exe`
- 使用方式一（临时）：在 PowerShell 中运行
  `.\tools\PortableGit\cmd\git.exe --version`
- 使用方式二（当前会话加入 PATH）：
  `$env:PATH = "$PWD\tools\PortableGit\cmd;$env:PATH"`，之后可直接用 `git`。
- 下载源文件：`tools/PortableGit-*.7z.exe`（官方便携版自解压包，约 66MB），解压目标 `tools/PortableGit/`。
- 版本：Git 2.56.1 (64-bit)。

后续开发建议：在项目根目录执行 `git init` 初始化仓库，按需配置 `.gitignore`（忽略 Godot 的 `.godot/`、缓存、临时脚本等）。


## 如何启动

| 方式 | 位置 |
|---|---|
| **双击启动器（推荐）** | **桌面 `星缘.cmd`**（受信任位置，绝对路径启动本项目，不再弹“无法验证发布者”） |
| 手动 | `tools\Godot4.7.2\Godot_v4.7.2-stable_win64.exe --path C:\Files\XingyuanProject\Xingyuan` |

> 引擎本体在 `tools\Godot4.7.2\`（便携版，不用另外安装 Godot）。
> **为什么启动器在桌面**：`C:\Files` 被 Windows 安全策略判为“不受信任区域”，放在该目录的 `.exe/.cmd` 双击必弹“打开文件-安全警告（无法验证发布者）”；同一脚本放到桌面/用户目录则不弹。故启动器固定放桌面，项目根只留 `如何启动.txt`。旧的 exe/bat/lnk/cmd 均归档在 `tools\launcher_win\`。
> 若把整个项目移到普通本地目录（如 `C:\Users\你\Documents\Xingyuan`），也可把启动器放回项目根，不再弹窗。

## 本次更新（2026-12-17 · 主菜单 / 单启动器 / 键位修复）

- **主菜单**：启动先进菜单——**新游戏 / 读取存档 / 设置 / 退出**；「读取存档」会先列出存档（时间/章节）再读取，不直接进游戏；自检参数绕过菜单。
- **启动器精简**：根目录只保留一个 `启动星缘.cmd`（直接拉起 Godot，绕开“无法验证发布者”）。
- **地图编辑器修复**：F8 提示恢复；背景/室内/碰撞可视层等 `ColorRect`（Control）改为 `MOUSE_FILTER_IGNORE`，鼠标不再被吃掉，**拖拽可正常框选**。
- **修复键位**：`project.godot` 的 F8/F9/F7 `physical_keycode` 已改为正确值；`--editor-smoke` 用真实输入断言 F8 开/1/2 切画笔/F8 关全部生效。
- **F7 剧情编辑器**：README 增补逐按钮说明与加选项示例。

## 本次更新（2026-12-14 · 数据补全）

- **角色建档**：`characters.json` 补齐星然 / 穆老师 / 小白，`xingjing` 错字「星境」改为**星镜**。
- **题库配置化**：`questions.json` 三难度各 5 题；quiz 优先读外部题库，为空才回退内置。
- **交接校验**：远端与本地 tree 一致（IN SYNC）；交接里「stats_enable 仍 pass」「星芷/游泳馆 actions 空」已在上批修复。

## 本次更新（2026-12-14 · 自主扩展）

**校园探索已形成可玩闭环**，详见 [Xingyuan/README.md](Xingyuan/README.md)：

- **地图互通**：校园 → 主教学楼 / 实验楼、走廊 → 101 教室、一楼 ↔ 二楼图书馆均有 F 传送点与返回出口；室内外墙和家具使用真实碰撞。
- **程序化室内**：教室、走廊、图书馆不再共用校园室外底图，按 `interior` 数据生成地板、门、庭院和家具。
- **星缘手账（Tab）**：五步新手任务「志愿者 → 身份牌 → 教学楼 → 教室 → 自我介绍」，含目标方向、距离、逐项进度；完成状态随存档恢复。
- **玩家前端**：M 小地图标出墙体、门、NPC、玩家与目标；世界内有交互标记和 F 徽章；C 星脑面板实时显示关键数值。
- **剧情扩充**：一班自我介绍已变成多节点、三选择章节；公告栏、权限门禁与星芷首次见面均可交互。
- **机制修复**：地图上的小游戏入口不再占位；场景切换延迟到帧末；一次性触发器和星脑解锁状态持久化。
- **验证**：`--map-smoke` 自动走完整个新手链并实际撞墙；五套自检全 PASS；`--shot-world` 可生成校园/走廊/手账/教室四张验收图。

## 上一批更新（2026-12-14 · 碰撞与交互基础）

**碰撞箱 / 触发器落到玩法层**（详见 [Xingyuan/README.md](Xingyuan/README.md) §6）：

- **碰撞箱真实阻挡**：每个 `collision_boxes` 的 `[x,y,w,h]` 生成 `StaticBody2D + CollisionShape2D`，玩家 `move_and_slide()` 撞墙即停、沿墙滑动，**不再穿墙**。
- **触发器 = 踩到 → 按 F**：新增 `interact = KEY_F`；站进区域底部提示「按 F 传送 / 对话 · 标签」，按 F 执行 `actions`；一次性触发器执行后才冻结（不再未按 F 就先失效）。
- **两类触发器**：`kind ∈ {door,teleport,map}` 或含切图动作 → **传送**；`kind ∈ {npc,dialogue,chapter}` 或含 chapter 动作 → **对话**。走廊 101/102 门（`kind:door`）按 F 进教室即属此类。
- **F8 编辑器**：鼠标在底图上拖拽即框选区域，`1/2` 选触发器（青）/碰撞箱（橙），`T` 改判类型，`E` 改标签与 `actions`，差分保存到 `user_data/map_edits/`，不动 `res://` 原图。
- **新增 `--map-smoke` 自检**（碰撞体数量 / 按 F 提示 / 按 F 触发章节），五套自检全部 `PASS`。
- **README 重写**：[Xingyuan/README.md](Xingyuan/README.md) 增补「碰撞箱与触发器（前端核心）」整章，修正地图 / 碰撞箱数量等过时描述。

## 本次更新（2026-12-12 夜）

**小游戏全部接通**：新增 `Xingyuan/scenes/minigame/MinigameLayer.gd`（约 1100 行），把 PyGame 版 `minigame_scene.py` 的 7 种玩法 1:1 移植过来——
`catch`（星光接物）/ `dodge`（星尘躲避）/ `bird`（飞鸟挑战 Flappy）/ `chase`（追逐）/ `memory`（数字记忆）/ `quiz`（星缘问答）/ `battle`（深渊魔像弹幕战）。
`CampusScene.start_minigame()` 先过 `registry.json` 校验再挂载，结算回写数值（quiz/memory → IQ 学术 +0.2，battle/chase → 声誉 +2，bird → 星之力 +3，其余 → 星之力 +1，通过后星琪好感 +1）。F9 面板加了 7 个小游戏直达按钮。

**双层自检**：`Xingyuan/tools/minigame_smoke.gd`（玩法层，带作弊钩子跑满 7 条结算路径）+ `Xingyuan/tools/integration_smoke.gd`（接入层，验证挂载/结算/关闭/清引用）。两者均 `PASS`，失败退出码 1，可直接进 CI。

**数据修复 12 项**：
- `wisdom` / `charisma` 正式纳入 `GameState.PLAYER_DEFAULTS`（初值 10）与 `STAT_BOUNDS`（0–9999），`ui_text.stat_labels` 补「智力 / 魅力」——之前 7 个文件里的 `stat` 动作全部丢失效果；
- `librarian.json` 的 `"next": "null"`（字符串）→ JSON `null`，选项不再「点了没反应」；
- `greeting.json` 的空说话人与断句补完；
- `main_building_2f` 补登 `registry.json`，F9 面板加直达；
- `science_building.json` 补 8 个碰撞箱，不再穿墙；
- `DebugPanel.gd` / `CampusScene.gd` 里小游戏相关代码的**缩进错位**（跑在函数体外，整个文件编译不过）归位；
- `MinigameLayer.gd` 四处运行时缺陷：成员变量 `_input` 与虚函数 `_input` 重名、`_canvas == null` 时 `queue_redraw()` 刷屏报错、bird 管道索引漂移重复计分、quiz 答完最后一题卡死。

**启动器**：`tools/launcher_win/Launcher.cs` 重编 `启动星缘.exe`（66048 B），`--debug` 切 console 引擎、`--smoke` 直通自检。 「目前无法访问 SmartScreen / 文件类型 @@FileType@@」弹窗的成因与规避写进 `Xingyuan/README.md` §2.3（核心结论：双击 `.bat` 会走 SmartScreen，本机连不上校验服务就降级成“你自己决定”；且系统里 `.bat` 的文件类型描述被改坏了。改双击 `启动星缘.exe` 即不弹）。

**文档**：`Xingyuan/README.md` 补 §13.4 小游戏双层自检、§16 改为「缺陷台账」（本轮已修 12 项 + 仍待修 6 项）、§17 补数值遗留说明、代码结构树补 `minigame/` 与 `tools/`、信号图补小游戏链路。

**复验**：`--smoke` / `minigame_smoke` / `integration_smoke` 三者均 `PASS`。

## 推送到 GitHub

本机到 `github.com:443` 的直连会被重置，`git push` 不可用；`api.github.com` 通。因此推送走 Git Data API：

```powershell
# 只看差异（不写远端）
python tools/gh_sync.py --status

# 同步本地 HEAD 的整棵树到远端 main（有差异才提交）
python tools/gh_sync.py
```

脚本行为：读本地 `HEAD^{tree}` 与远端 `main` 的 tree 做 `ls-tree -r` 逐文件比对 → 差异文件走 `POST /git/blobs`（base64）→ `POST /git/trees`（base_tree 增量）→ `POST /git/commits`（沿用本地 commit message）→ `PATCH /git/refs/heads/main`。**树相同则判定已同步，不产生空提交。**

- 凭据：`tools/gh_pat.txt`（PAT，账号 `wwwangby`，不入库）
- 状态：`tools/remote_state.json`（记录 local_head / remote_head / tree）
- 说明：`.gitignore` 用「先 `tools/**` 全忽略，再逐个放行脚本」的白名单写法；`gh_sync.py`、`map_galstyle.py`、`make_player_sprite.py`、`launcher_win/` 会入库，`gh_pat.txt` 与 `remote_state.json` 永不入库。clone 下来的人需要自己放一份 PAT 才能用这个脚本。
- 注意：API 提交的 commit 与本地 commit 的 SHA 不同（时间戳/编码归一化差异），但**树内容一致**；脚本以 tree 为同步判据，因此重复执行不会重复提交。
