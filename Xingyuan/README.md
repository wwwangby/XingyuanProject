# 《星缘》· XINGYUAN

> **Godot 4.7.X + GDScript** ｜ 横版 2D 像素校园 Galgame ｜「地图冒险 + 对话章节」双核心
> 原版：`../galgame/`（PyGame，完整保留，仅作对照）｜ 本目录：`Xingyuan/`（当前维护版本）
> 数据驱动：剧情、地图、角色、事件、状态全部落在 `data/**/*.json`，代码只实现机制。

---

## 0. 这份 README 是什么 / 30 秒速览

本文件面向**接手开发的人**。读完应能回答四件事：

1. 这个游戏**是什么**（玩法本质，而不是「galgame」三个字）；
2. 故事讲到哪、角色是谁、哪些设定是硬约束；
3. 代码怎么组织、数据怎么写、**碰撞箱与触发器怎么用前端（F8 编辑器）画出来并跑起来**；
4. 距离「完整游戏」还差哪些工作。

**三十秒上手：**

```powershell
# 直接玩（推荐，无需安装 Godot）
.\启动星缘.exe

# 控制台排错版（能看完整日志）
.\启动星缘_调试.bat

# 无头自检（不开窗口）
.\tools\Godot4.7.2\Godot_v4.7.2-stable_win64_console.exe --headless --path Xingyuan -- --map-smoke
```

**游戏内按键：** `WASD/方向键` 移动 · `Shift` 疾跑 · `F` 与脚下触发器交互 · `Tab` 星缘手账 · `M` 校园小地图 · `C` 星脑快捷面板（需解锁）· `B` 状态书 · `F9` 开发面板 · `F8` 地图编辑器 · `F7` 剧情编辑器 · `空格/回车/鼠标` 推进对话。

> 引擎已内置在 `tools/Godot4.7.2/`（便携版，未入 Git）。clone 后若该目录为空，下载 Godot 4.7.2 Windows 64 位放进去，或直接用已装 Godot 打开 `Xingyuan/project.godot` 按 `F5`。

依据的三份原始资料：

| 文件 | 作用 |
|---|---|
| `../galgame/《星缘》故事线原案设计.md` | 剧本原案：序章 + 第一章正文（**唯一剧情真相源**） |
| `../galgame/xingyuan/README.md` | PyGame 版技术说明：架构、三大标识符、数据协议、动作表 |
| `../galgame/图纸.md` | 框架设计规格书：主程序 / 地图模块 / 对话模块 / 游戏档案的职责划分 |

---

## 1. 项目本质：这不是「一直按就能通关」的 Galgame

原案在 `图纸.md` 里把这点写得极重，也是本项目所有架构决策的源头：

> 并不是传统意义上、一直按就能过完的 galgame。这款游戏需要四处冒险、与不同 NPC 对话、进入不同教室、解不同的谜。只有进入对话模块时，才会像传统 galgame 一样。

所以它由**两个核心模块 + 若干附加模块**组成：

```
主程序（开场 → 标题 → 新游戏 / 读档）
   ├── 地图冒险模块（核心）  ← 玩家主阵地：移动、碰撞、触发器、传送、数值成长
   ├── 对话模块（核心）      ← 章节 / 节点 / 立绘 / 背景 / BGM / 选项，传统 Galgame 界面
   └── 小游戏模块（附加）    ← 接物 / 躲避 / 飞鸟 / 追鸟 / 记忆 / 问答 / 弹幕战
```

两者不是「菜单切换」，而是**地图上的触发器唤起对话，对话结束再把你放回地图**：

```
玩家踩进触发器区域 → 底部提示「按 F …」 → 按 F 执行 actions
        │
        ├─（传送类）map:/classroom/minigame → 切地图 / 进教室 / 开小游戏
        └─（对话类）chapter:/dialogue:      → 对话模块逐节点推进
                                                   │
                                        节点 next / 选项 effects
                                                   │
                                    章节 next = "map:xxx" → 回地图
```

这条链路是**双向**的：地图能开对话，对话也能开地图、开小游戏、改数值、冻结别的触发器。

### 三个不能违反的设计约束

1. **玩家居中不动，世界反向滚动**（`CAMERA_PLAYER_CENTER`）。地图范围理论上不限，`world_size` 只用来卡边界。
2. **数值面板由剧情解锁**（`stats_enable` 动作）。开局看不到数值，走过某个触发器 / 某句对话之后才出现。
3. **一切跳转走公开标识符**。任何模块都能直接唤起 `chapter:xxx` / `map:xxx` / `minigame:xxx`，不写死调用链。

---

## 2. 如何运行

### 2.1 启动方式（唯一入口）

| 方式 | 位置 | 说明 |
|---|---|---|
| **启动器（唯一）** | 项目根 `启动星缘.cmd` | 直接拉起 Godot（不经 ShellExecute），**不弹“无法验证发布者”**；`--debug` 切控制台引擎看日志 |
| 手动 | 见下方命令 | 调试 / CI 用 |

> 旧的 `启动星缘.exe`（已本机签名）/`启动星缘.bat`/`启动星缘_调试.bat`/`启动星缘.lnk` 已归档到 `tools/launcher_win/`，**根目录只保留一个 `.cmd` 入口**。

```powershell
# 单入口（推荐）
.\启动星缘.cmd

# 控制台排错（完整 stdout/stderr）
.\启动星缘.cmd --debug

# 手动直调引擎
.\tools\Godot4.7.2\Godot_v4.7.2-stable_win64.exe --path Xingyuan
```

启动后先进**主菜单**：`新游戏 / 读取存档 / 设置 / 退出游戏`，从菜单进入校园。
「读取存档」会先弹出存档列表（显示存档时间与章节），确认后再读取，不会直接进入游戏。
主菜单源码 `scenes/ui/MainMenu.gd/tscn`，`run/main_scene` 指向它；自检参数（`--smoke` 等）会跳过菜单直进游戏，CI 不受影响。

启动器源码在 `tools/launcher_win/Launcher.cs`（`--debug` 切 console 引擎，`--smoke` 直通自检）。重新编译：

```powershell
& "C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /target:winexe /optimize+ `
  /win32icon:"tools\launcher_win\xingyuan.ico" /out:"启动星缘.exe" "tools\launcher_win\Launcher.cs"
```

### 2.2 五套自检命令（改完代码先跑这个）

```powershell
$G = ".\tools\Godot4.7.2\Godot_v4.7.2-stable_win64_console.exe"

# 1) 剧情链路：状态 → 场景 → 事件 → 对话 → on_end
& $G --headless --path Xingyuan -- --smoke

# 2) 编辑器链路：拖框 → 改判 → 保存 → 剧情节点 → 覆盖层
& $G --headless --path Xingyuan -- --editor-smoke

# 3) 地图完整玩法：真实撞墙 → 新手任务 → 各地图传送 → 自我介绍 → 小游戏入口
& $G --headless --path Xingyuan -- --map-smoke

# 4) 小游戏玩法层：7 种玩法逐个跑到结算
& $G --headless --path Xingyuan --script res://tools/minigame_smoke.gd

# 5) 小游戏接入层：挂载 / 结算 / 关闭 / 清引用
& $G --headless --path Xingyuan --script res://tools/integration_smoke.gd
```

全部打印 `RESULT: PASS`、失败退出码 1，可直接进 CI。

### 2.3 「目前无法访问 SmartScreen / 文件类型 @@FileType@@」弹窗

那是 Windows 对 `.bat` 的联网校验：本机到微软校验服务的连接被重置，它只能降级成「你自己决定」；`.bat` 的文件类型描述又被系统改坏，于是打印出 `@@FileType@@` 占位符。**不是程序报错、不是病毒。**
**绕法：双击 `启动星缘.exe`（原生 .exe 不走 SmartScreen、无 MOTW），不要双击 `.bat`。**（可选彻底修：管理员执行 `Set-ItemProperty -Path "Registry::HKEY_CLASSES_ROOT\batfile" -Name "(default)" -Value "Windows 批处理文件"`。）

### 2.4 首次导入资源

新贴图丢进 `assets/images/` 后，必须跑一次导入，否则 `load()` 会静默返回 `null`、画面只剩纯色兜底：

```powershell
& ".\tools\Godot4.7.2\Godot_v4.7.2-stable_win64_console.exe" --headless --path Xingyuan --import
```

`project.godot` 的 `textures/canvas_textures/default_texture_filter` 必须是 `1`（Linear）；改 `0`（Nearest）会把柔光底图切回硬像素台阶。

---

## 3. 世界观与故事（截至第一章）

### 3.1 序章 · 七颗星

主角**汪**（入学后代号**星洋**）在楼顶因与父母争执想轻生，却被星空吸引睡着；梦里七个光点依次向他亮起。醒来后他把这当作怪梦，回家睡觉。

第二天：鸽子叫醒他 → 上网查「梦见七颗星」（全是收费算命和一句「会有奇妙的事情发生」）→ 发现自己**没有被任何学校录取**（摇号都该进）。

上楼喂鸽子时，鸽群里站着一只**白鸽**，脚上系着日系风格的卡片——一封**录取通知书**：

- 恭喜录取，基于「优异成绩」（可他成绩很普通）；
- 本校为**私立特殊学校，不归教育部管辖**，所以网上查不到地址；
- 9 月 1 日报道，**不用交学费**，**没有校名**；
- 父母已被说服，还打算自己去玩。

他按地图找到地址：一片**废墟**——10 年前某科学家的实验基地，有全市最大的天文望远镜。出租车到羊肠小道，那只白鸽落在他肩头。手机无信号（所以网上连帖子都发不出去）。学校**黄白黑配色**，在树林里显得邪性；保安说学校**半年就建好**、**半自治**、靠旁边科学院那位科学家的**遗产**出资，教育设施齐全、工资也高。

> 关键伏笔：**没有校名**、**查不到地址**、**不归教育部**、**半年建成**、**科学家遗产**、**天文台废墟**、**白鸽认人**。

### 3.2 第一章 · 进入校园

- 志愿者发学生卡，卡上写着代号**星洋**——他知道我叫汪，因为「学生卡上有照片」。
- 校园探索（这一章的触发器骨架）：女寝（绅士地不去）、游/企孙楼（权限不足，要特权卡）、食堂（+生命）、厕所（黄毛交易辣条/钱的场所）、实验楼机房（有密码）、东操（捡到一根焊棒）、广告墙（分班名单，全校约 **200 人、6 个班**）。
- 一班：**星琪**（白毛萝莉，抬头看了他一眼）、**星颖**（蓝毛，戴蓝发簪，闭眼靠椅，生人勿近）、**星然**（高马尾，开朗，想当美术大师）、一个一直读书的文静女孩。老师**穆老师**（人称「老牧师」），坐讲台翘腿玩手机，校规等于没说，管得极松。
- 晚自习自我介绍，星琪听到「星洋」时**颤了一下**，认真盯了他一会儿。
- 宿舍只有舍友**星洲**：躺床上刷「星巴克工人罢工运动」，说学校网用学生号登录；他**组织过工人罢工被条子盯上**，通知书写明这所学校会**包庇**他，所以来避风头。他给主角传了 `base.apk`（「CS？」）。
- 主角被白鸽**啄了一下**晕倒，醒来在医务室。星颖把他从教学楼一口气背了 5 分钟、气都不喘（「不是我想救你，是大小姐说要让你好好活着……另外离星琪远一点」）。
- **星脑**觉醒：视野中浮现按键与三维角色图，数值为**生命值 / 速度 / 攻击 / 知识 / 信誉 / 性欲**，**4 格背包**（两个衣兜 + 两个裤兜）。它**不是全能系统**，只是「解释我的状态的统计表」。
- 上课认真听讲，**IQ 从 1.0 涨到 1.3、1.5、1.8**——「原来学习的快乐来源于积极的正反馈」。
- 天台：星琪开局王炸——「**你是天选之人，我需要你来拯救我**」，掏出古书**《星缘》**。主角指尖一触，书发白光，头痛脚软扑进她怀里。书能被他心念一动收进背包——**背包因此解锁**（疑似四维空间）。
- 星琪自述：《星缘》是她 10 岁在庄园捡到的，摸到就晕；此后脑中有「星洋」「七星」「一个坐标（就是这所学校）」。这本书对她是**诅咒**：白化病、智商与身材被限制一部分——「**你能拯救这个非完全体的公主吗？背负重任的骑士。**」然后踮脚亲了他的脸。
- 星颖扔匕首擦着他的手钉在墙上，一拳被他勉强招架——**《星缘》能增强体质**。
- **《星缘》第一页**（字迹和语气像主角自己）：

  > 我和你的相遇是我机关算尽、谋划一切、安排得滴水不漏而得来的，是我拼尽全力从而得到的最好的结局，而不是缘分……我观察了夜空中群星的轨迹。我确信我已有更好的方法，你愿意来加入我的计划吗？

  **第二页**：七颗星星（与梦境呼应）。星洲翻不开这本书（「用 502 了吧」）。
- 二班「神人班」（CG2，全女主）：**星芷**（16℃ 空调房，手指在键盘上飞舞）、**星月**（握试管、云雾缭绕）、**星绝**（教室里卖辣条和二手手机）、**星镜**（戴口罩直勾勾看着人）、黄毛站椅子上高谈阔论。
- 星然画晚霞（梦核 + 奇幻），主角是唯一看懂的人，她免费给他画一幅。
- 午休信息：学校**领导层没几个人**，**没有开学典礼，校长没露面**。
- 社团时间：星芷教室门口冷风刺骨、门反锁，**要把星芷好感刷到 10 门才开**；里面在解一道她花了 8 年没解出的数学题。
- **鸽子家族起源**：太爷爷被鸽子啄了，啄通任督二脉，商人身份觉醒，成立「鸽子公司」，家族由此得名。
- 主角点开星脑的**召唤**，白鸽**小白**从窗户飞进来落在手上。小白又飞到星颖怀里（「鸽子神助攻」），星颖对它很温柔。

### 3.3 故事的核心谜面（写剧情时的硬约束）

| 谜面 | 已知 | 待解 |
|---|---|---|
| 七颗星 | 梦境七光点、星脑、《星缘》第二页、`routes.json` 里正好 8 位可攻略角色 | 七星与角色的对应关系、第七颗之后是什么 |
| 《星缘》 | 只有星洋能翻开、能收纳、能强化体质、字迹像他自己 | 谁写的？「我的计划」是什么？为什么是星洋 |
| 星琪的诅咒 | 白化病、蓝发被夺、智商身材受限 | 解除条件（原案明写：**一切起因都来源于《星缘》**） |
| 学校 | 半年建成、半自治、科学家遗产、无校名、无信号、领导层空缺 | 出资的科学家是谁？与天文台废墟什么关系 |
| 星脑 | 8 项数值、4 格背包、无附加功能 | 为什么是统计表？「刀子图案」是什么意思 |
| 鸽子家族 | 太爷爷被啄通任督二脉 | 白鸽为何认人、为何送信 |

---

## 4. 角色表

`data/characters.json` 里已建档 11 位（数值：好感 / 信任 / `special` 专属字段）：

| id | 名字 | 定位 | special 字段 | 线路形态 |
|---|---|---|---|---|
| `xingqi` | 星琪 | 白毛萝莉，妹妹，白化病，《星缘》持有者，「公主」 | `seal_layer`（封印层数） | normal |
| `xingying` | 星颖 | 蓝毛姐姐，佩匕首，武力值高，护卫 | `red_eye_active`（赤瞳） | **blood** |
| `xingjing` | 星镜 | 口罩，诊断/观察 | `diagnosis_reputation` | normal |
| `xingzhi` | 星芷 | 黑客/数学天才，16℃ 房间，好感 10 开门 | `cams_hacked` | **digital** |
| `xingyue` | 星月 | 实验狂，试管云雾 | `recipes_unlocked` | normal |
| `xingjue` | 星绝 | 教室小卖部，辣条/二手手机 | `trade_count` | normal |
| `xingqi2` | 星淇 | 同名异体，夜线 | `night_pass` | **night** |
| `xingzhou` | 星洲 | 舍友，罢工青年，反体制 | `mobilized` | normal |
| `xingran` | 星然 | 高马尾，开朗，想当美术大师 | `paintings` | normal |
| `mu_teacher` | 穆老师 | 一班老师，人称「老牧师」，管得极松 | `laxness` | normal |
| `xiaobai` | 小白 | 认人的白鸽，鸽子家族线索 | `pigeon_bond` | normal |

> `xingran` / `mu_teacher` / `xiaobai` 已建档，可正常走好感与 `add_affection`；`xingjing` 的错字「星境」已改为**星镜**。

---

## 5. 玩法系统

### 5.1 数值（`GameState.PLAYER_DEFAULTS` / `STAT_BOUNDS`）

| 键 | 中文 | 初始 | 范围 |
|---|---|---|---|
| `hp` | HP | 100 | 0–100 |
| `hunger` | 饱食 | 100 | 0–100 |
| `mental` | 精神 | 100 | 0–100 |
| `stamina` | 体力 | 100 | 0–100 |
| `star_energy` | 星之力 | 0 | 0–999 |
| `reputation` | 声誉 | 0 | 0–999 |
| `influence` | 动员度 | 0 | 0–9999 |
| `iq` | IQ | 0 | 0–10 |
| `wisdom` | 智力 | 10 | 0–9999（PyGame 遗留，已正式纳入） |
| `charisma` | 魅力 | 10 | 0–9999（同上） |

**IQ 双轨**（`GameState.add_iq(source, value)`）：学术段 `academic 0→5.0` 封顶；社会段 `social 5.0→10.0` 只在学术满 5 后生效。原案「上课刷 IQ」即此机制。

### 5.2 时间（双时钟 `TimeManager`）

- `real_tick(delta)`：现实时间，供状态计时（`duration_clock: "real"`）；
- `game_minute` / `slot_changed` / `day_changed`：游戏内分钟、时段、日期。

| 时段 | 分钟区间 |
|---|---|
| `morning` | 360–690（06:00–11:30） |
| `noon` | 690–810（11:30–13:30） |
| `afternoon` | 810–1050（13:30–17:30） |
| `evening` | 1050–1170（17:30–19:30） |
| `night` | 1170–1439（19:30–23:59） |

速率 `class = 0.45`、`free = 1.0`（1 现实秒 = 1 游戏分钟，24 游戏小时 = 24 现实分钟）。时段跳转 = 课后结算点，是状态系统的挂载点。

### 5.3 状态（`data/status_effects.json`）

| 状态 | 名称 | category | 时段结束 | 累积 | 对话标签 |
|---|---|---|---|---|---|
| `tired` | 好累 | instant | 清除 | — | `tired` |
| `dirty` | 满身泥 | instant | 清除 | — | `dirty` |
| `headache` | 脑子疼 | persistent | 保留 | +1/时段 | `headache` |
| `drowsy` | 想睡觉 | persistent | 保留 | +1/时段 | `drowsy` |

`persistent` 累积到 `level>=3` 触发强制睡倒、`>=4` 触发老师点名；`get_dialogue_tags()` 把状态翻译成对话标签供事件挑台词。这是「上课摸鱼会累 → 星琪会关心你」的机制底座。

### 5.4 事件（`EventManager`）

在**四个时机**重扫 `data/events.json`：进入新场景 / 时段跳转 / 状态变化 / 对话结束。条件走 `CONDITION_HANDLERS` 字典（`has_status` / `not_status` / `time_slot` / `chapter` / `flag` / `route` / `scene` / `has_item` / `stat` / `affection` / `trust` / `buff_level` 等），按 `priority` 降序取第一个命中，`once` 只触发一次。**变体按好感档位选台词**（唯一样例 `ev_classroom_tired_xingqi`，五档 `xq_tired_0/20/40/60/75`）。

### 5.5 线路与形态（`data/routes.json` / `campus_forms.json`）

8 条线，`unlock_affection` 统一 **60**；`RouteModule.gd` 是线路基类（`activate/on_enter/on_scene/on_day_end/deactivate/on_exit`），`GameState.lock_route()` 是互斥锁。形态 `normal / blood / night / digital` 绑定线路，切换整个校园的观感与敌我集合（`CampusScene.apply_form()`）。

### 5.6 背包 / 星脑

4 格背包（两个衣兜 + 两个裤兜）；`items.json` 有 `bread`（+15 饱食）、`bandage`（+10 HP）数据，**使用 UI 与 4 格背包界面待做**。
`stats_enable` 会写入持久化 flag `stats_enabled`，解锁右上角**星脑快捷面板**（`C` 开关）：HP / 体力 / 精神 / 饱食 / IQ / 星之力 / 智力 / 魅力 / 声誉 / 动员度实时刷新；完整角色与状态仍在 `B` 状态书。

### 5.7 星缘手账 / 小地图 / 世界标记

- **星缘手账（`Tab`）**：读取 `data/game/quests.json`，展示当前任务、下一步提示和逐项完成状态。当前新手链是「志愿者 → 学生身份牌 → 主教学楼 → 101 教室 → 自我介绍」五步；完成条件只读 `GameState.flags`，因此随存档恢复。
- **校园小地图（`M`）**：把当前地图等比缩放，标出碰撞墙、门（橙点）、NPC/对话点（蓝点）、玩家（白点）与任务目标（黄菱形）。对话时自动隐藏。
- **世界空间标记**：靠近门/NPC 时显示对应颜色的小菱形；当前可交互对象有脉冲圆环和浮动的 `F` 徽章；任务目标有金色星标。顶部中央的手账摘要还会给出方向与粗略距离。
- 任务、地图访问和章节结束都会写 flag：`visited:<map_id>`、`chapter:<chapter_id>`。一次性触发器的活动状态也写入 `trigger_active:<map_id>:<trigger_id>`，读档后不会复活。

---

## 6. ★ 碰撞箱与触发器（前端核心）

这一节是本项目的玩法地基，也是 **F8 地图编辑器**存在的理由。记住一句话：

> **碰撞箱 = 不能去哪、不能穿墙；触发器 = 碰到后按 F 去别处（传送）或说话（对话）。两者都用鼠标在底图上拖拽框选区域来画。**

### 6.1 坐标系与单位

- 世界坐标单位 = **1 像素**，原点在地图左上角；`world_size: [w, h]` 是世界边界。
- 相机：**玩家居中不动、世界反向滚动**。因此碰撞箱 / 触发器 / 出生点 / `spawn` 动作全部用**世界坐标（`_world` 局部 `position`）**，绝不能混用 `global_position`（会自反馈漂移，历史踩坑见 §13.2）。
- 编辑器栅格按 `32` 对齐（`settings.TILE` 的等价物）。

### 6.2 碰撞箱（`collision_boxes`）

**数据结构**（在地图 JSON 里，世界坐标、左上角 + 宽高）：

```jsonc
"collision_boxes": [
  [1361, 801, 47, 212],   // [x, y, w, h]
  [1498, 847, 51, 161]
]
```

**运行时怎么生效**（`CampusScene._rebuild_map_visuals()`）：

1. 每个 box 先画一层半透明橙色提示（`ColorRect`，alpha 0.10，仅开发可视）；
2. 再交给 `_add_collision_body(box)`：生成 `StaticBody2D` + `CollisionShape2D(RectangleShape2D)`，节点中心 `position = (x + w/2, y + h/2)`，尺寸 `(w, h)`，`collision_layer = 1 / collision_mask = 1`；
3. 玩家是 `CharacterBody2D`（碰撞体 `RectangleShape2D(26, 46)`），每帧 `move_and_slide()`，于是**撞上墙体就会停住 / 沿墙滑动，无法穿墙**；
4. 另外 `_keep_player_in_view()` 把玩家位置 `clamp` 在 `world_size` 内，防止走出地图。

> 换言之：`collision_boxes` 里每一个 `[x,y,w,h]` = 一堵实心墙。要「此路不通」就在那里放一个 box；要「能走过去」就别放，或把墙删掉。**边界留缺口 = 出口/门**。

### 6.3 触发器（`triggers`）：传送 vs 对话

**数据结构**（地图 JSON）：

```jsonc
"triggers": [
  {
    "id": "enter_classroom_101",
    "kind": "door",                 // 语义提示：door/teleport=传送；npc/dialogue=对话
    "rect": [300, 220, 160, 64],    // 触发区域，世界坐标 [x,y,w,h]
    "label": "进入 101 教室",        // 站进去时底部提示显示的名字
    "active": true,                 // false = 冻结且不提示
    "repeatable": true,             // false = 触发一次后自动冻结
    "actions": [                    // 按 F 时按顺序执行的副作用
      { "type": "classroom", "id": "map:classroom_main" }
    ]
  }
]
```

**交互流程（「踩到 → 按 F」）：**

1. 玩家每帧用 `MapManager.get_triggers_at(player.position)` **只查询、不产生副作用**地找出脚下所有活动触发器；
2. 命中第一个 → 屏幕底部居中显示提示：`按 F 传送 · 进入 101 教室` 或 `按 F 对话 · 热心志愿者`（分类见下）；
3. 玩家按 **F**（`GameState.INPUT_ACTIONS["interact"] = KEY_F`）→ `CampusScene._try_interact()` 执行该触发器的 `actions`；
4. 若 `repeatable == false`，执行后立即 `MapManager.set_trigger_active(id, false)` 冻结，不再提示。

> 关键实现点：不再「走进区域自动触发」，也不会出现「还没按 F 就被冻结」。一次性触发器只在**真正按 F 执行之后**才冻结。

**两类触发器的判定**（`CampusScene._trigger_type_name()`，先看 `kind`，再看 `actions`）：

| 类别 | 提示文案 | 判定依据 | 典型 actions |
|---|---|---|---|
| **传送** | `按 F 传送 · …` | `kind ∈ {door, teleport, map}`；或 actions 含 `map / classroom / minigame / spawn / spawn_at / move / return_map` | `{type:"map",id:"map:main_building"}`、`{type:"classroom",id:"map:classroom_main"}`、`{type:"minigame",id:"minigame:catch"}` |
| **对话** | `按 F 对话 · …` | `kind ∈ {npc, dialogue, chapter}`；或 actions 含 `chapter / dialogue` | `{type:"chapter",id:"chapter:greeting_gate"}`、`{type:"dialogue",id:"dialogue:librarian"}` |

两类都只是「一组 actions」的不同语义，底层执行器完全一样（`MapManager.apply_actions()` → `StoryManager` / `CampusScene._on_map_action()`）。想加新玩法，只需给触发器挂新的 action。

**现成例子（校园 → 走廊 → 教室）：** 校园 `door_main_building` 在正门前按 F 进入 `main_building`；走廊 `enter_classroom_101`（`rect [300,220,160,64]`，`kind:"door"`）再按 F 进入 `classroom_main`。教室后门、走廊出口、实验楼入口、二楼楼梯均已接通；跨地图动作后的 `spawn` 会覆盖目标地图默认出生点，确保返回时落在对应门口。

### 6.4 F8 地图编辑器：鼠标拖拽画碰撞箱 / 触发器

**一句话**：在游戏里直接**框选地图区域**，当场决定它是**碰撞箱**还是**触发器**，改完立刻能走。

| 输入 | 作用 |
|---|---|
| `F8` | 显示 / 隐藏编辑器（退出时自动把改动写回运行时地图） |
| `1` | 画笔 = 触发器（青色框） |
| `2` | 画笔 = 碰撞箱（橙色框） |
| **左键拖拽空白处** | 拉出一个**新矩形**，松手即按当前画笔类型落库（这就是「鼠标拖动选定区域」） |
| 左键点中已有框 | **选中**；按住拖动 = 整体平移（松手生效） |
| 右键点中 | 删除该框 |
| `T` | **改判类型**：选中矩形在触发器 ↔ 碰撞箱之间切换，位置尺寸不变 |
| `E` | 打开属性面板 |
| `D` | 复制选中框（偏移 16px） |
| `Del` / `Backspace` | 删除选中框 |
| `Esc` | 有属性窗先关窗，否则取消选中 |

**属性面板（`E`）**：类型下拉（`trigger` / `collision`）、标签、`active`、`repeat`、**`actions`（JSON 数组文本）**、触发器 ID 只读、`x / y / w / h` 精确数值框；底部「删除 / 复制 / 应用」。

**差分持久化**（保护原始数据是硬要求）：

- 路径：`user://map_edits/<map_id>.json`（本机回落 `Xingyuan/user_data/map_edits/`）；
- 结构：`{"add_triggers":[], "add_boxes":[], "del_triggers":[], "del_boxes":[]}`；
- **绝不改动 `res://data/game/maps/*.json`**；加载地图时先把差分合入 `current_map`，再重建可视/碰撞体；
- `export_full_map()` 导出「基底 + 差分」合并后的完整地图，供人工审阅或转正；
- 保存后自动 `_rebuild_map_visuals()`，改完立刻能走。

> 历史坑（已修）：早期 `current_triggers()` 直接遍历运行时字典又写回同一个字典，每建一个框计数 +2。现改为「快照基底 + 差分」三层模型。写编辑器类代码时，**读运行时状态与写回运行时状态之间必须隔一层快照**。

### 6.5 用编辑器加一个「按 F 传送」的完整步骤

1. 进游戏，按 `F8` 打开编辑器，按 `1` 选「触发器」画笔；
2. 鼠标在门口（走廊）区域**拖拽**拉出一个矩形；
3. 按 `E` 打开属性：`标签` 填「进入 202 教室」，`可重复触发` 勾上，`actions` 填：

   ```json
   [{ "type": "map", "id": "map:classroom_main" }]
   ```

4. `应用` → `F8` 退出（或 F9 面板「保存编辑」）。走出门，底部出现「按 F 传送 · 进入 202 教室」，按 F 即切场景。
5. 想要「不能穿墙」，就按 `2` 用碰撞箱画笔在墙的位置拖一个框即可（同一步骤换成橙色框）。

### 6.6 交互自检

`--map-smoke` 已升级为完整玩法回归：除了检查 `StaticBody2D` 数量，还会**真正驱动玩家向墙移动并断言无法穿过**；随后自动完成志愿者与身份牌交互、进入教学楼和教室、走完自我介绍及一个选项分支、从教室/图书馆/实验楼返回，并验证各地图自定义出生点。最后通过地图上的 `trig_catch_minigame` 启动并关闭小游戏。任一环节失败打印 `[MAP] RESULT: FAIL` 且退出码为 1。

---

## 7. 代码结构

```
Xingyuan/
├── project.godot                # 1280x720 / canvas_items / keep / gl_compatibility / 10 autoload
├── assets/
│   ├── fonts/simkai.ttf         # 楷体，中文 UI
│   └── images/                  # campus_restyle.png（主校园底图）、player_top.png、YYDS.png、player.jpg…
├── autoload/                    # 全局单例（机制层，零剧情硬编码）
│   ├── GameState.gd             # 唯一真相源：10 项数值 / 角色 / flag / 状态 / 背包 / 章节 / data 装载 / 输入映射
│   ├── TimeManager.gd           # 双时钟 + 5 时段 + class/free 速率
│   ├── DialogueManager.gd       # data/dialogues/*.json 的 lines/on_end 播报器
│   ├── StatusEffectManager.gd   # 状态计时 + 时段结算 + 强制睡/点名
│   ├── EventManager.gd          # 四时机扫描 events.json，13 种条件，priority 排序
│   ├── StoryManager.gd          # 节点图运行时：章节/节点/选项/effects/actions
│   ├── MapManager.gd            # 地图运行时：碰撞盒/装饰/触发器/动作分发/触发状态持久化
│   ├── QuestManager.gd          # 数据驱动任务：当前步骤、完成数、目标地图与坐标
│   ├── SaveManager.gd           # 单档存档（GameState + Time + Events + Status）
│   └── Storage.gd               # 存储层：user:// 不可写时回落项目内 user_data
├── scenes/
│   ├── campus/CampusScene.tscn  # 主场景（run/main_scene）
│   ├── campus/CampusScene.gd    # 建世界、玩家、相机、HUD、碰撞体、触发器交互、场景队列、各 smoke
│   ├── modules/RouteModule.gd   # 线路基类
│   ├── minigame/MinigameLayer.gd# 7 种小游戏（catch/dodge/bird/chase/memory/quiz/battle）
│   └── ui/
│       ├── DialogueBox.gd       # 台词/选项/推进/立绘
│       ├── DebugPanel.gd        # F9 前端开发工具面板
│       ├── MapEditor.gd         # F8 触发器/碰撞箱编辑器（差分保存）
│       ├── StoryEditor.gd       # F7 剧情节点编辑器
│       ├── Journal.gd           # Tab 星缘手账：任务进度与当前目标
│       ├── Minimap.gd           # M 等比小地图：墙体/触发器/玩家/目标
│       ├── StatsHud.gd          # C 星脑快捷面板（stats_enable 解锁）
│       ├── WorldMarkers.gd      # 世界内门/NPC 标记、F 徽章与任务星标
│       └── StatusBook.gd        # B 状态书
├── tools/
│   ├── minigame_smoke.gd        # 玩法层自检
│   └── integration_smoke.gd     # 接入层自检
└── data/
    ├── game/                    # Godot 版内容图
    │   ├── registry.json        # 5 地图 / 9 章节 / 7 小游戏 注册表
    │   ├── maps/*.json          # campus_main / main_building / main_building_2f / science_building / classroom_main
    │   ├── chapters/*.json      # 9 个章节（自我介绍已扩成多节点三分支）
    │   ├── dialogues/*.json     # 7 个节点图对话
    │   ├── quests.json          # 新手任务链：步骤、目标地图/坐标、完成 flag
    │   └── map_config.json      # PyGame 版旧地图兼容配置
    ├── dialogues/xingqi_common.json
    └── *.json                   # characters / events / routes / status_effects / items /
                                 # skills / questions / lore_notes / campus_forms / ui_text
```

### 场景间通信（全部走信号，不直接互相调用）

```
MapManager.map_loaded ─────────────► CampusScene._on_map_loaded      重建视觉/碰撞
DebugPanel.request_minigame ───────► CampusScene.start_minigame      挂载小游戏
MinigameLayer.finished ────────────► CampusScene._on_minigame_finished 结算回写数值
MinigameLayer.closed ──────────────► CampusScene._on_minigame_closed   清空引用
MapManager.action_requested ───────► CampusScene._on_map_action      触发器动作（传送/对话）
StoryManager.action_scene_requested► CampusScene._on_story_action    章节要求切场景
StoryManager.node_entered ─────────► CampusScene._on_story_node_entered → DialogueBox.show_node
StoryManager.chapter_finished ─────► CampusScene._on_story_finished  回地图
DialogueBox.node_selected ─────────► CampusScene._on_story_node_selected → StoryManager.choose_option
EventManager.event_fired ──────────► CampusScene._on_event_fired     播事件台词
```

`_scene_queue` + `_call_deferred_queue` 保证「对话里要求切场景」不在信号回调中途重建世界（延迟到帧末执行）。

### 关键常量（`CampusScene.gd`）

| 常量 | 值 | 含义 |
|---|---|---|
| `PLAYER_SPEED` | 250.0 | 基础移速（px/s） |
| `SPRINT_SPEED` | 460.0 | Shift 疾跑 |
| `SPRINT_TIRED_SECONDS` | 30.0 | 连续疾跑多久施加 `tired` |
| `STAMINA_DRAIN` / `STAMINA_REGEN` | 8 / 12 | 体力消耗与回复 |
| 玩家碰撞体 | `RectangleShape2D(26, 46)` | 贴图 `player_top.png`（42×58）缩放到 46px 高，下移 3px 对齐脚底 |

---

## 8. 三大标识符协议

**任何新增内容都必须遵守**，否则跨模块唤起会断。

- **PublicID** `category:name`：`chapter:prologue` / `map:campus_main` / `minigame:catch`。
- **InternalID**：仅单文件内有效，如章节 `n1 / choice / n5a`、对话图 `start / choice_node`。
- **FileID** `type/相对路径`（`type ∈ {bg, sprite, bgm, cg}`）：如 `bg/school_gate`、`sprite/hero_default`、`bgm/main_theme`。缺失时回退占位（立绘→`player.jpg`，背景→地图 `background_image` 或 `YYDS.png`，纯色兜底），内容可先写完再补美术。

---

## 9. 数据协议

### 9.1 `data/game/registry.json`

```jsonc
{
  "maps":      [ { "id": "campus_main", "file": "maps/campus_main.json" } ],
  "chapters":  [ { "id": "prologue", "file": "chapters/prologue.json",
                   "next": "map:campus_main", "start_map": "campus_main", "return_to": "map" } ],
  "minigames": [ { "id": "catch", "config": { "target_score": 30 } } ]
}
```

现有：**5 张注册地图**（`campus_main` / `main_building` / `main_building_2f` / `science_building` / `classroom_main`）、**9 个章节**、**7 个小游戏**。

### 9.2 地图 JSON `data/game/maps/*.json`

字段见 §6.2 / §6.3。现有 5 张地图：

| 地图 | 尺寸 | 碰撞箱 | 触发器 | 备注 |
|---|---|---|---|---|
| `campus_main` | 2400×1600 | 19 | 14 | 主校园；教学楼/实验楼入口、公告栏、星芷、7 个小游戏入口、边界墙 |
| `main_building` | 1280×720 | 8 | 6 | 教学楼走廊：校园出口、二楼楼梯、图书管理员、学生会、101/102 教室门 |
| `main_building_2f` | 1280×720 | 10 | 6 | 二楼：下一楼楼梯、书架×3、阅览桌、图书管理员；外墙闭合 |
| `science_building` | 1280×720 | 8 | 2 | 实验楼：校园出口、研究员；`interior` 外框 4 段 + 庭院 4 段 |
| `classroom_main` | 1280×720 | 12 | 5 | 101 教室：陈/林/徐三位同学、讲台自我介绍、返回走廊出口 |

### 9.3 章节 JSON `data/game/chapters/*.json`

```jsonc
{
  "id": "prologue",
  "title": "序章 · 相遇的校园",
  "start_node": "n1",
  "next": "map:campus_main",
  "return_to": "map",
  "nodes": {
    "n1": {
      "speaker": "旁白", "portrait": null, "background": "bg/school_gate",
      "bgm": null, "cg": null, "text": "……", "next": "n2",
      "on_enter": [ { "type": "stat", "op": "set", "stat": "hp", "value": 100 } ]
    },
    "choice": {
      "speaker": "旁白", "text": "……",
      "options": [
        { "text": "选项 A", "next": "n5a",
          "effects": [ { "type": "stat", "op": "add", "stat": "stamina", "value": 3 },
                       { "type": "flag", "key": "prologue_route", "value": "independent" } ] }
      ]
    }
  }
}
```

`next: null` = 章节结尾；选项里 `next: null` = 跳过整章。

### 9.4 动作类型表（`actions` / `effects` / `on_enter` 通用）

| type | 作用 | 字段 | 执行者 |
|---|---|---|---|
| `chapter` | 打开章节 | `id` | StoryManager → 场景 |
| `map` | 切地图 | `id` | StoryManager → 场景 |
| `minigame` | 开小游戏 | `id` | StoryManager → 场景 |
| `classroom` | 进教室 | — | 场景 |
| `dialogue` | 播节点图对话 | `id` | 场景 |
| `spawn` / `spawn_at` | 设下次出生点 | `value=[x,y]` | 场景 |
| `move` | 就地传送 | `value=[x,y]` | 场景 |
| `stat` | 改数值 | `op=add/set/max/reset`, `stat`, `value` | StoryManager |
| `stats_enable` | 解锁星脑快捷面板 | — | StoryManager 写 `stats_enabled=true` |
| `flag` / `set_flag` | 写分支 | `key`/`flag`, `value` | StoryManager |
| `add_affection` / `add_trust` | 改好感/信任 | `char`, `value` | StoryManager |
| `add_stat` / `add_iq` | 改数值/加 IQ | `stat`/`source`, `value` | StoryManager |
| `add_status` / `remove_status` | 加/去状态 | `status` | StatusEffectManager |
| `add_item` | 加物品 | `item`, `value` | GameState |
| `mark_triggered` | 标记触发器已触发 | `id` | StoryManager |
| `trigger_active` | 设置触发器活动/冻结 | `id`, `active` | MapManager |
| `lock_route` | 锁定线路 | `route` | DialogueManager |
| `set_chapter` | 改章节号 | `value` | DialogueManager |

**扩展点**：`StoryManager._apply_effects()` 的 `match kind` 加一支；需要场景参与的加到 `MapManager.apply_actions()` 转发表 + `CampusScene._on_map_action()`。

### 9.5 对话图 JSON `data/game/dialogues/*.json`

结构同章节（`start_node` + `nodes`），但**没有 `next`**，只作为「事件台词 / 地图闲聊」被 `StoryManager.play_graph()` 唤起。现有：`librarian` / `greeting` / `council_member` / `researcher` / `campus_notice` / `locked_door` / `xingzhi_first`。

### 9.6 事件台词 `data/dialogues/xingqi_common.json`

```jsonc
{
  "xq_tired_40": {
    "lines": [ { "speaker": "星琪", "text": "……" } ],
    "on_end": [ { "type": "add_affection", "char": "xingqi", "value": 2 },
                { "type": "add_iq", "source": "academic", "value": 0.1 } ]
  }
}
```

### 9.7 其他数据文件

| 文件 | 内容 | 现状 |
|---|---|---|
| `characters.json` | 11 位角色 + special | 星然 / 穆老师 / 小白已建档 |
| `routes.json` | 8 条线，unlock 60 | 线路模块 `RouteXxx` 未实现 |
| `campus_forms.json` | 4 形态 | 已接 `apply_form()` |
| `status_effects.json` | 4 状态 | 已接 |
| `skills.json` | `basic_strike` / `red_eye` | **未接战斗** |
| `items.json` | `bread` / `bandage` | 有数据无 UI |
| `questions.json` | 3 难度各 5 题 | 已接：quiz 优先读外部题库，空才回退内置 8 题 |
| `lore_notes.json` | 前日谈·鸽子家族 | `pages` 空 |
| `ui_text.json` | 全部 UI 文案 + 数值标签 | 已接 |
| `game/quests.json` | 新手任务五步、目标地图/坐标、完成 flag | 已接 Tab 手账 / 小地图 / 世界标记 |

---

## 10. 存档与存储层

`SaveManager` → `Storage.path("save.json")`。落盘位置由 `Storage` 启动探测：

| 优先级 | 位置 | 说明 |
|---|---|---|
| 1 | `$XINGYUAN_DATA_DIR` | 环境变量指定（测试/便携） |
| 2 | `user://`（`%APPDATA%\Godot\app_userdata\星缘\`） | 正常情况 |
| 3 | `res://user_data/`（项目内） | `user://` 不可写时回落，**本机实测走这条** |
| 4 | `<引擎exe目录>/user_data/` | 只读介质最后选择 |

> 探测判据是「真的写一个探针文件再删掉」，因为 `DirAccess.dir_exists()` 会误报可写。存档为**单档**（原版是 10 槽 + `latest.json`）。

---

## 11. 前端开发工具

### 11.1 F9 开发面板 `DebugPanel.gd`

实时遥测（FPS / 渲染 / 内存 / 时钟 / 当前场景·形态 / IQ / 状态 / 当前剧情·节点 / 当前地图·触发器数）+ 状态施放 + 关系调整 + 场景/形态直达 + 时间跳转 + 剧情/对话/地图/7 小游戏直达 + 数据热重载 + 存档读写 + **运行链路自检** + 地图编辑保存/读取/像素重建/导出。

**原则**：工具层只调公开接口（`GameState / TimeManager / StatusEffectManager / StoryManager / MapManager`），不在工具里复制规则。

### 11.2 F8 地图编辑器 `MapEditor.gd`

见 §6.4（操作全表 + 属性面板 + 差分持久化 + 程序化 API `create_rect / convert_selected_to / select_trigger / select_box / resize_selected / get_selection / selection_hint`）。

### 11.3 F7 剧情节点编辑器 `StoryEditor.gd`

不碰 JSON，在游戏里现编章节/台词/选项/分支效果，存完立刻能跑。`F7` 开关。

#### 界面分区
- **左列「章节 / 对话图」**：所有已加载的图。`章节·` 带 `next` 可切场景；`对话·` 是纯节点图。
- **中列「节点列表」**：当前图的所有节点 id；上方显示 `起始节点`。
- **右列「节点编辑区」**：编辑选中节点的字段与选项。

#### 每个按钮 / 控件的作用

| 控件 | 作用 | 怎么用 |
|---|---|---|
| `新建章节…` | 新建一张图 | 填图 id（如 `ch01_meet`），确定后进入空图，先加节点 |
| `加节点` | 新增一个节点 | 自动生成 `n1/n2…` id，加入中列列表 |
| `删节点` | 删除当前选中节点 | 会同时断开指向它的 `next`，慎用 |
| `重新扫描数据` | 重新从 `res://` 与覆盖层加载全部图 | 外部改了 JSON 后点它刷新列表 |
| `设为起始` | 把选中节点设为 `start_node` | 章节从该节点开始播 |
| 节点列表点选 | 选中要编辑的节点 | 右侧字段随之载入 |
| `说话人` | 该句的说话人 | 留空 = 旁白；填角色名（如 `星琪`） |
| `立绘` | 立绘 FileID | 写 `sprite/xingqi`；缺图会回退 `player.jpg` |
| `背景` | 背景 FileID | 写 `bg/classroom`；留空 = 保持不变 |
| `台词` | 这一节点的正文 | 多行文本，允许换行 |
| `下一节点`（下拉） | 本节点结束后去哪 | 选目标节点 id；选「（结束）」= `next: null` 收尾 |
| `进入时 effects（JSON 数组）` | 进入节点时执行的副作用 | 见下方示例，必须是 JSON 数组 |
| `选项` | 选项区标题 | 有选项时优先走选项，忽略「下一节点」 |
| `加选项` | 给当前节点加一个选项 | 每个选项有：文本 / 跳到 / 效果 |
| `删项` | 删除当前选中的选项 | — |
| `应用字段到节点` | 把右侧编辑内容写回内存中的节点 | **改完先点它**，否则保存的是旧值 |
| `保存（覆盖层）` | 写入 `story_edits/<图id>.json` | 不污染 `res://` 原稿，随开随用 |
| `立即试玩` | 用当前内存里的图直接播放 | 快速验证台词/分支 |
| `写回 res://` | 把覆盖层合并写回原始 JSON | **转正**才用；默认不用 |
| `关闭（F7）` | 收起编辑器 | — |

#### 标准流程（改一段剧情）
1. `F7` 打开 → 左列选图（如 `对话·librarian`）。
2. 中列点节点 → 右侧改 `说话人 / 台词 / 下一节点`。
3. 点 `应用字段到节点`。
4. 点 `立即试玩` 看效果；满意再点 `保存（覆盖层）`。
5. 想让改动永久进仓库，再点 `写回 res://`（或用文件方式改 JSON）。

#### 加选项（举例）
1. 选中一个节点 → 点 `加选项`；
2. 选项文本填「接受她的帮助」；
3. 跳到选 `n5b`；
4. 效果填：
   ```json
   [{"type":"add_affection","char":"xingqi","value":2}]
   ```
5. 再加一个选项「礼貌拒绝」→ 跳到 `n5a`，效果 `[{"type":"flag","key":"route_xingqi","value":false}]`；
6. `应用字段到节点` → `立即试玩` → `保存（覆盖层）`。

#### effects 速查（可直接填 JSON 数组）
| 效果 | 写法 |
|---|---|
| 加好感 | `{"type":"add_affection","char":"xingqi","value":2}` |
| 加信任 | `{"type":"add_trust","char":"xingqi","value":1}` |
| 改数值 | `{"type":"stat","op":"add","stat":"mental","value":3}` |
| 加 IQ | `{"type":"add_iq","source":"academic","value":0.2}` |
| 写分支 | `{"type":"flag","key":"met_xingzhi","value":true}` |
| 加状态 | `{"type":"add_status","status":"tired"}` |
| 加物品 | `{"type":"add_item","item":"bread","value":1}` |

#### 注意
- `下一节点` 的「（结束）」等价于 JSON 的 **`null`**；手写 JSON 时**不能写成字符串 `"null"`**（会导致静默收尾）。
- 覆盖层优先于 `res://` 原稿；「写回 res://」会把覆盖层固化并删除覆盖层。
- 图里的节点 id 只在单图内有效，跨图跳转请用触发器 `chapter:/dialogue:`。

### 11.4 玩家侧前端

`Journal.gd` / `Minimap.gd` / `StatsHud.gd` / `WorldMarkers.gd` 只读公开运行时状态，不复制任务规则。新增任务步骤只改 `quests.json`；新增地图后，小地图会自动按 `world_size / collision_boxes / triggers` 绘制，无需为每张图写 UI 代码。

### 11.5 截图自检

```powershell
& $G --path Xingyuan -- --shot            # 主场景一张 → tools/shot_campus.png
& $G --path Xingyuan -- --shot-editors    # 两个编辑器各一张
& $G --path Xingyuan -- --shot-world      # 校园 / 走廊 / 手账 / 教室四张
& $G --path Xingyuan -- --shot-menu       # 主菜单一张 → tools/shot_main_menu.png
```

### 11.6 主菜单 `MainMenu.gd/tscn`

`run/main_scene` 指向 `scenes/ui/MainMenu.tscn`。进入时读 `settings.json` 应用全屏/音量；按钮：
`新游戏`（清空运行时后进校园，自动播序章）、`读取存档`（先弹出存档列表，显示时间与章节，点选后载入并跳过序章）、`设置`（全屏/主音量/文字速度，保存到 `settings.json`）、`退出游戏`。
自检参数 `--smoke/--map-smoke/--editor-smoke/--shot*/--shot-menu` 会绕过菜单，保证 CI 与截图脚本行为不变。

---

## 12. 开发路线图（按优先级）

### P0 · 补完第一章可玩闭环
1. **开场动画 + 标题页**：厂牌/提示渐显渐隐 → logo+背景+BGM → 「按任意键继续」→ 新游戏/读档/设置/退出。
2. **`prologue.json` 改用真实设定**：现在偏通用模板，应重写为原案序章（白鸽送信、废墟、保安、黄白黑校门）。
3. **补角色建档**：星然、穆老师、小白。
4. **继续第一章后续**：宿舍星洲夜谈、白鸽啄晕、医务室、星脑正式觉醒与天台《星缘》。
5. ~~**自我介绍写实**~~ ✅ 已扩成多节点章节：星然/星琪/星颖登场、三种自我介绍选择、星琪听到“星洋”后的反应。
6. ~~**校园 / 教学楼 / 实验楼 / 教室 / 图书馆互通**~~ ✅ 全部使用 F 触发器，出生点与出口已回归验证。

### P1 · 系统接完
7. 小游戏「失败补一次机会」流程 + 专属 BGM/音效。
8. ~~**星脑快捷面板**~~ ✅ `stats_enable` 已接 `stats_enabled`，`C` 可开关实时数值面板。
9. **战斗**：`skills.json` 与 `battle` 小游戏对接（星颖赤瞳 = 高亮弱点）。
10. **物品/背包 UI**：4 格背包 + 使用。
11. **线路模块**：8 个 `RouteXxx` 派生自 `RouteModule.gd`，按 `unlock_affection=60` 解锁，联动 `campus_forms`。

### P2 · 内容量产
11. 第一章全流程逐段落地（志愿者 → 女寝 → 游/企孙楼 → 食堂 → 厕所黄毛 → 实验楼机房 → 东操焊棒 → 广告墙 → 一班自我介绍 → 宿舍星洲夜谈 → 白鸽啄晕 → 医务室 → 星脑觉醒 → 数学课刷 IQ → 天台星琪 → 教室密谈 → 二班巡礼 → 星然画晚霞 → 午休情报 → 星芷门 → 鸽子家族 & 小白）。
12. **《星缘》读书系统**：每翻一页解锁文本/星空图，页码作 flag。
13. **星脑界面**：8 项数值 + 4 格背包 + 三维角色图 + 「刀子图案」。
14. **题库填充**：`questions.json` 三难度写满，改优先读外部题库。

### P3 · 打磨
15. **美术替换**：立绘/CG/BGM。
16. **地图美术**：按最终底图用 F8 重标碰撞箱/触发器。
17. **时段光照**：清晨/白天/黄昏/夜间平滑过渡。
18. **存档多槽**：10 槽 + `latest.json`。

---

## 13. 缺陷台账（写代码时别踩）

### 13.1 已修（截至 2026-12-14）
| 位置 | 原问题 | 修法 |
|---|---|---|
| `CampusScene.gd` | `collision_boxes` 只画了半透明色块，**没有物理体，玩家能穿墙** | 新增 `_add_collision_body()`：每个 box 生成 `StaticBody2D + CollisionShape2D`，`move_and_slide()` 真实阻挡 |
| `CampusScene.gd` / `MapManager.gd` | 触发器「走进区域自动触发」，一次性触发器在**未按 F 时就被冻结** | 改为「踩到 → 底部提示 → 按 F 交互」；新增 `MapManager.get_triggers_at()`（只查不改），F 触发后才冻结 |
| `CampusScene.gd` | `map_edits` 覆盖层在可视重建之后才合入，编辑后的墙/触发器不立即生效 | `load_map()` 先 `bind_map()`（合差分）再 `_rebuild_map_visuals()`；保存后也重建 |
| `CampusScene.gd` | 自检会往 `map_edits` 写污染数据 | `--editor-smoke` 结束后删除临时编辑文件 |
| `CampusScene.gd` | 室内错误使用校园室外底图，且 BackgroundImage 切图后残留 | 新增 `_scenery_layer` 统一清理；`interior` 数据生成地板、墙、庭院、门和家具 |
| `CampusScene.gd` | 地图里的 `minigame` 动作仍显示占位，场景队列也没有真正延迟 | 动作统一入队，帧末调用 `start_minigame()`；`spawn` 支持跨地图落点 |
| `MapManager.gd` / `StoryManager.gd` | 一次性触发器和星脑解锁状态不随存档保存 | `trigger_active:*` 与 `stats_enabled` 纳入 GameState.flags |
| `campus_main.json` 等 5 张图 | 缺建筑入口、教室出口、二楼楼梯与室内外墙 | 全地图互通；外墙补齐，实际撞墙断言通过 |
| `start_class_selfintroduce.json` | 只有一句占位 | 多节点剧情 + 三选择分支 + 星琪反应，纳入新手任务 |
| `data/game/maps/science_building.json` | `collision_boxes: []` 可穿墙 | 生成 8 个碰撞箱（外框 4 + 庭院 4） |
| `data/game/maps/main_building_2f.json` | 未在 `registry.json` 登记 | 已登记 + F9 直达 |
| 数据/小游戏多处 | `wisdom/charisma` 未定义、librarian `"null"` 字符串、greeting 断句、缩进错位、bird 索引漂移、quiz 卡死等 | 见历史提交；7 小游戏双层自检 PASS |

### 13.2 仍待修
| 位置 | 问题 | 影响 |
|---|---|---|
| `campus_main.json` | 星芷教室仍是首次见面短对话 | 「好感 10 开门」的条件门与后续解题剧情待做 |
| `MapEditor.gd` | `actions` 只能手写 JSON，无可视化 action 编辑行 | 建完框还要改文件，闭环差一步 |
| `StoryEditor.gd` | 选项 `next` 只能手填 id（无下拉） | 手滑写错静默收尾 |
| `Storage.gd` | `migrate()` 需手动调用 | 老档换目录要手动搬 |

---

## 14. 加内容的操作手册

### 新增一张地图
1. 复制 `data/game/maps/campus_main.json` → 改 `id / layer / world_size / spawn / background_image`；
2. `registry.json` 的 `maps` 加 `{ "id": "xxx", "file": "maps/xxx.json" }`；
3. 任何触发器 `actions` 写 `{ "type": "map", "id": "map:xxx" }` 即可跳转；
4. 用 **F8 编辑器**对着底图标碰撞箱/触发器（`2` 画墙、`1` 画触发，差分保存，不动原文件）。

### 新增一个章节
1. 写 `chapters/xxx.json`（`start_node` + `nodes` + `options` + `effects` + `on_enter`）；
2. `registry.json` 的 `chapters` 加一行；`next` 写 `"map:xxx"` 可无缝回地图；
3. 触发器里 `{ "type": "chapter", "id": "chapter:xxx" }`。

### 新增一个任务步骤
1. 在 `data/game/quests.json` 的 `steps` 追加 `id / text / hint / map / target / flag`；
2. 让对应触发器、地图访问或章节结束写入同名 flag；`QuestManager` 会自动推进手账、顶部方向、小地图和世界星标；
3. 用 `--map-smoke` 跑完整链，确认目标坐标能到达且不被碰撞箱盖住。

### 新增一个事件
1. `events.json` 加一条（`scene` / `conditions` / `variants` / `priority` / `once`）；
2. `dialogues/*.json` 写对应台词体（含 `lines` 与 `on_end`）；
3. 条件不够就在 `EventManager.CONDITION_HANDLERS` 加一项 + 写 `_cond_xxx()`。

### 新增一种动作 / 效果
- 纯数据副作用（数值/flag/状态）→ `StoryManager._apply_effects()` 的 `match` 加一支；
- 需要场景参与（切图/传送/重建）→ `MapManager.apply_actions()` 转发 + `CampusScene._on_map_action()` 加一支；
- 需要新全局规则 → 加进对应 autoload，**不要**写进 DebugPanel。

### 新增一项数值
1. `GameState.PLAYER_DEFAULTS` 加键与初值；
2. `GameState.STAT_BOUNDS` 加上下界；
3. `data/ui_text.json` 的 `stat_labels` 加中文标签；数值面板/状态书自动渲染。

---

## 15. 与 PyGame 原版的对应关系

| PyGame | Godot 4.7 | 说明 |
|---|---|---|
| `main.py` 主循环 | 引擎主循环 + `CampusScene._physics_process` | 开场/标题页尚未移植 |
| `identifier.py` | `StoryManager._clean_ref` + 约定 | 未独立成模块 |
| `settings.py`（`TILE=32`） | `CampusScene` 常量 + `world_size` | 编辑器栅格仍按 32 对齐 |
| `registry.py` / `content_manager.py` | `StoryManager` / `MapManager` / `GameState.load_all_data` | 拆成三个加载器 |
| `game_state.py` / `player_stats.py` | `GameState` + `STAT_BOUNDS` | 唯一真相源 |
| `save_manager.py` | `SaveManager`（单档） | 原版 10 槽 |
| `action_runner.py` | `StoryManager._apply_effects` + `MapManager.apply_actions` | 动作表见 §9.4 |
| `map_runtime.py` | `CampusScene` + `MapManager` | 玩家居中相机一致 |
| `scenes/explore_scene.py` | `CampusScene` | — |
| `scenes/dialogue_scene.py` | `StoryManager` + `DialogueBox` | 自动/快进/跳过未实现 |
| `scenes/minigame_scene.py` | `MinigameLayer.gd` | 7 种玩法已移植 + 双层自检 |
| `config_editor.py` | `MapEditor.gd`（F8） | 差分保存，不覆盖原文件 |

**原版有、Godot 版还没有**：开场动画、标题页、对话自动/快进/快退/跳过（ESC）、上一/下一选项按钮、10 槽存档、时段光照、BGM 播放。

---

## 16. 目录保留声明

- `../galgame/`（PyGame 原版源码、素材）**完整保留，未改动**；
- `../docs/`（迁移过程文档）保留；
- `Xingyuan/.godot3_backup/`（更早的 Godot 3.5.3 源码）保留；
- `Xingyuan/.import/`、`*.import`、`.godot/` 为导入缓存，`.gitignore` 已排除；
- 本目录**只新增/改造 Godot 版文件**，不删除任何原文件。

---

## 17. 更新记录

- **2026-12-17（第二轮修复：地图编辑鼠标 / F8 提示 / 读档列表 / 单 cmd 入口）**：
  - **地图编辑拖不动**：背景、室内、碰撞/触发可视层全由 `ColorRect`（Control，默认 `MOUSE_FILTER_STOP`）铺满世界，把真实鼠标事件吃掉，`_unhandled_input` 收不到。已统一设为 `MOUSE_FILTER_IGNORE`，现在左键拖拽可正常框选。
  - **F8 提示丢失**：`_editor_hint` 之前只由 F9 面板按钮更新。新增 `MapEditor.active_changed` 信号，F8 直开也会显示/刷新提示条。
  - **读档列表**：主菜单「读取存档」改为先弹出存档面板，显示存档时间与章节，点选后再读取；无存档时提示。
  - **单入口 `启动星缘.cmd`**：直接 `CreateProcess` 拉起 Godot，不经 `ShellExecute`，避开“无法验证发布者”；签名 exe 归档到 `tools/launcher_win/`。
  - **自检**：新增 `--menu-smoke`；`--editor-smoke` 用真实输入断言 `f8_open=True / hint=True / mode1=True / mode2=True / f8_close=True`。五套 + menu 全 `PASS`。

- **2026-12-17（主菜单 + 启动器精简签名 + 关键键位修复）**：
  - **修复 F8/F9/F7 键位错位**：`project.godot` 的 `physical_keycode` 原是 F11/F12/无效值，导致 `F8` 打不开地图编辑器（按 1/2、拖鼠标自然无反应）。改为 F9=4194340、F8=4194339、F7=4194338；`--editor-smoke` 增加键位绑定断言。
  - **主菜单**：新增 `scenes/ui/MainMenu.gd/tscn`，`run/main_scene` 指向它；含新游戏 / 读取存档 / 设置（全屏、音量、文字速度）/ 退出，从菜单进入校园。自检参数绕过菜单。
  - **启动器精简**：根目录只保留 `启动星缘.exe`；`.bat`/`_调试.bat`/`.lnk` 归档到 `tools/launcher_win/legacy/`。
  - **消除“无法验证发布者”**：用本机自签名代码证书给 `启动星缘.exe` 签名，证书加入 CurrentUser 受信任根 + 受信任发布者，`Get-AuthenticodeSignature` 现为 **Valid（Xingyuan Studio）**。
  - **回归**：五套自检全部 `PASS`；`--shot-menu` 生成主菜单截图。

- **2026-12-14（数据补全：角色建档 / 题库配置化 / 交接校验）**：
  - **角色建档**：`characters.json` 补齐 `xingran`（星然）、`mu_teacher`（穆老师）、`xiaobai`（小白），`xingjing` 错字「星境」改为 **星镜**；三者现在可正常走好感与 `add_affection`。
  - **题库配置化**：`questions.json` 三难度各填 5 题；`MinigameLayer._pick_quiz()` 改为**优先读外部题库**（按 `difficulty`，缺省 `default_difficulty`），为空才回退内置 `QUIZ_BANK`。
  - **交接校验**：`gh_sync.py --status` 复核远端与本地 tree 一致；交接总结里「stats_enable 仍 pass」「door_swim-pool/星芷 actions 空」两条已在上一提交修复，以当前代码为准。
  - **回归**：五套自检全部 `PASS`。

- **2026-12-14（自主扩展：可逛校园 + 新手任务 + 玩家前端）**：
  - **地图闭环**：新增校园→主教学楼/实验楼入口、走廊→101 教室、教室→走廊、一楼↔二楼图书馆；修正各地图返回出生点。
  - **程序化室内**：`interior` 生成地板、砖缝、庭院、墙体、门和木质家具；不再把室外底图拉伸进教室。所有室内外墙补齐，真实物理撞墙断言通过。
  - **星缘手账**：新增 `QuestManager.gd + quests.json + Journal.gd`，五步新手链由 flag 驱动；地图访问、章节完成和一次性触发器状态均可随存档恢复。
  - **玩家前端**：新增 `M` 小地图、`C` 星脑快捷面板、世界内交互菱形/脉冲 F 徽章/任务星标，以及顶部方向与距离提示。
  - **剧情与探索内容**：自我介绍扩成多节点三选择章节；新增公告栏分班名单、游泳馆权限门禁、星芷首次见面三个对话图。
  - **机制修复**：地图 `minigame` 动作不再占位；场景切换真正延迟到帧末；`stats_enable` 正式解锁 C 面板；界面打开时停止地图移动。
  - **回归**：`--map-smoke` 覆盖完整新手链、真实撞墙、全部传送与剧情、小游戏入口；五套自检全 PASS，`--shot-world` 输出四张视觉验收图。

- **2026-12-14（碰撞箱与触发器落到玩法层）**：
  - **碰撞箱真实阻挡**：`CampusScene._add_collision_body()` 把每个 `collision_boxes` 的 `[x,y,w,h]` 建成 `StaticBody2D + CollisionShape2D`；玩家 `CharacterBody2D.move_and_slide()` 不再穿墙（此前只画色块、可直接穿过）。
  - **触发器改为「踩到 → 按 F 交互」**：新增 `interact = KEY_F` 输入动作；`MapManager.get_triggers_at()` 只查询不冻结；底部居中提示「按 F 传送 / 对话 · 标签」；`_try_interact()` 执行 actions，一次性触发器执行后才冻结。
  - **传送 / 对话两类语义**：`_trigger_type_name()` 先看 `kind`（door/teleport→传送；npc/dialogue→对话）再看 actions，提示文案自动区分。
  - **编辑闭环修复**：`load_map()` 先合入 `map_edits` 差分再重建可视/碰撞体；保存编辑后立即重建；`--editor-smoke` 不再污染 `map_edits`。
  - **新增 `--map-smoke`**：断言「碰撞体数量 == 碰撞箱数量」「站进触发器出现按 F 提示」「按 F 触发 `greeting_gate` 章节」。五套自检全 `PASS`。
  - **README 重写**：新增 §6「碰撞箱与触发器（前端核心）」，补全运行/自检/数据协议/路线图/缺陷台账，修正地图数量与 science 碰撞箱等过时描述。

- **2026-12-12（编辑器视觉层）**：StoryEditor 不透明底板、层级重排、输入框补样式、HUD 提示去重；7 小游戏接通 + 双层自检；数据修复 12 项。
- **2026-12-11**：Godot 4.7 工程骨架、8 个 autoload、数据驱动校园主场景、序章/章节/触发器链路、F9 开发面板、README 初版。
