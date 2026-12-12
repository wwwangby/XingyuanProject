# 《星缘》· XINGYUAN

> Godot 4.7.X + GDScript 实现 ｜ 横版 2D 像素校园 Galgame
> 原版：`../galgame/`（PyGame，完整保留）｜ 本目录：`Xingyuan/`（当前维护版本）
> 数据驱动：剧情、地图、角色、事件、状态全部落在 `data/*.json`，代码只实现机制。

---

## 0. 这份 README 是什么

本文件面向**接手开发的人**。读完它应当能回答四个问题：

1. 这个游戏**是什么**（玩法本质，而不是"galgame"三个字）
2. 故事**讲到哪了**、角色**是谁**、哪些设定是硬约束
3. 代码**怎么组织的**、数据**怎么写**、加内容**改哪里**
4. 距离"完整游戏"还差**哪些工作**

依据的两份原始文件：

| 文件 | 作用 |
|---|---|
| `../galgame/《星缘》故事线原案设计.md` | 剧本原案：序章 + 第一章正文（唯一剧情真相源） |
| `../galgame/xingyuan/README.md` | PyGame 版技术说明：架构、三大标识符、数据协议、动作表 |
| `../galgame/图纸.md` | 框架设计规格书：主程序/地图模块/对话模块/游戏档案的职责划分 |

---

## 1. 项目本质：这不是"一直按就能通关"的 Galgame

原案在 `图纸.md` 里把这点写得极重，也是本项目所有架构决策的源头：

> 并不是传统意义上的，一直按就能过完的 galgame。这款游戏需要四处冒险与不同的 NPC 对话，进入不同的教室，解不同的迷。只有进入对话模块时，才会像传统 galgame 一样。

所以它由**两个核心模块 + 若干附加模块**组成：

```
主程序（开场 → 标题 → 新游戏/读档）
   ├── 地图冒险模块（核心）  ← 玩家主阵地：移动、碰撞、触发器、传送、数值成长
   ├── 对话模块（核心）      ← 章节/节点/立绘/背景/BGM/选项，传统 Galgame 界面
   └── 小游戏模块（附加）    ← 接物/躲避/飞鸟/追鸟/记忆/问答/弹幕战
```

两者的关系不是"菜单切换"，而是**地图上的触发器唤起对话，对话的结束再把你放回地图**：

```
触发器(trigger) --actions--> chapter:xxx --> 对话模块逐节点推进
                                                │
                                      节点 next / 选项 effects
                                                │
                                    章节 next = "map:xxx" --> 回地图
```

这条链路是**双向**的：地图能开对话，对话也能开地图、开小游戏、改数值、冻结别的触发器。

### 三个不能违反的设计约束

1. **玩家居中不动，世界反向滚动**（`CAMERA_PLAYER_CENTER`）。地图范围理论上不限，`world_size` 只用来卡边界。
2. **数值面板由剧情解锁**（`stats_enable` 动作）。开局看不到数值，走过某个触发器/某句对话之后才出现，之后 `C` 键自由开关。
3. **一切跳转走公开标识符**。任何模块都能直接唤起 `chapter:xxx` / `map:xxx` / `minigame:xxx`，不写死调用链。

---

## 2. 世界观与故事（截至第一章）

### 2.1 序章：七颗星

主角**汪**（入学后代号**星洋**）在楼顶因与父母争执想轻生，却被星空吸引睡着；梦里七个光点依次向他亮起。醒来后他把这当作一场怪梦，回家睡觉。

第二天：鸽子叫醒他 → 上网查"梦见七颗星"（全是收费算命和一句"会有奇妙的事情发生"）→ 发现自己**没有被任何学校录取**（摇号都该进）。

上楼喂鸽子时，鸽群里站着一只**白鸽**，脚上系着日系风格的卡片——一封**录取通知书**：

- 恭喜录取，基于"优异成绩"（他成绩很普通）
- 本校为**私立特殊学校，不归教育部管辖**，所以网上查不到地址
- 9 月 1 日报道，**不用交学费**，**没有校名**
- 父母已被说服，还打算自己去玩

他按地图找到地址：一片**废墟**——10 年前某科学家的实验基地，有全市最大的天文望远镜。出租车到羊肠小道，那只白鸽落在他肩头。手机无信号（所以网上连帖子都发不出去）。学校**黄白黑配色**，在树林里显得邪性；保安说学校**半年就建好**，**半自治**，靠旁边科学院那位科学家的**遗产**出资，教育设施齐全、工资也高。

> 关键伏笔：**没有校名**、**查不到地址**、**不归教育部**、**半年建成**、**科学家遗产**、**天文台废墟**、**白鸽认人**。

### 2.2 第一章：进入校园

- 志愿者发学生卡，卡上写着代号**星洋**——他知道我叫汪，因为"学生卡上有照片"。
- 校园探索（这一章的触发器骨架）：女寝（绅士地不去）、游/企孙楼（权限不足，要特权卡）、食堂（+生命）、厕所（黄毛交易辣条/钱的场所）、实验楼机房（有密码）、东操（捡到一根焊棒）、广告墙（分班名单，全校约 **200 人、6 个班**）。
- 一班：**星琪**（白毛萝莉，抬头看了他一眼）、**星颖**（蓝毛，戴蓝发簪，闭眼靠椅，生人勿近）、**星然**（高马尾，开朗，想当美术大师）、一个一直读书的文静女孩。老师**穆老师**（人称"老牧师"），坐讲台翘腿玩手机，校规等于没说，管得极松。
- 晚自习自我介绍，星琪听到"星洋"时**颤了一下**，认真盯了他一会儿。
- 宿舍只有舍友**星洲**：躺在床上刷"星巴克工人罢工运动"，说学校网用学生号登录；他自己**组织过工人罢工被条子盯上**，通知书写明这所学校会**包庇**他，所以来避风头。他给主角传了 `base.apk`（"CS？"），聊社会现状与阶级。
- 主角被白鸽**啄了一下**晕倒，醒来在医务室。星颖把他从教学楼一口气背了 5 分钟、气都不喘（"不是我想救你，是大小姐说要让你好好活着……另外离星琪远一点"）。
- **星脑**觉醒：视野中浮现按键与三维角色图，数值为**生命值 / 速度 / 攻击 / 知识 / 信誉 / 性欲**，**4 格背包**（对应两个衣兜+两个裤兜）。它**不是全能系统**，只是"解释我的状态的统计表"，没有附加功能。
- 上课认真听讲，**IQ 从 1.0 涨到 1.3、1.5、1.8**——"原来学习的快乐来源于积极的正反馈"。
- 天台：星琪开局王炸——"**你是天选之人，我需要你来拯救我**"，掏出古书**《星缘》**。主角指尖一触，书发白光，头痛脚软扑进她怀里（"好平"）。书能被他心念一动收进背包——**背包因此解锁**（质量守恒被绕过，疑似四维空间）。
- 星琪自述：《星缘》是她 10 岁左右在庄园捡到的，摸到就晕，星颖来拉也晕，醒来**两个半小时**过去；此后脑中有"星洋""七星""一个坐标（就是这所学校）"。这本书对她是**诅咒**：白化病（本是蓝发、鸽子家族特征）、智商与身材被限制一部分——"**你能拯救这个非完全体的公主吗？背负重任的骑士。**"然后踮脚亲了他的脸。
- 星颖扔匕首擦着他的手钉在墙上，一拳被他勉强招架——**《星缘》能增强体质**。
- 教室对话（星琪与星颖）：星琪承认"装可爱是为了让他多用精力""初吻是为了更深的绑定""他的资料显示是纯情的处男，为人不错，被亲能稳住，可以加以信任和利用"；星颖被告知"**没有我手势不准出手**"。
- **《星缘》第一页**（字迹和语气像主角自己）：

  > 我和你的相遇是我机关算尽，谋划一切，安排的滴水不漏而得来的，是我拼尽全力从而得到的最好的结局，而不是缘分……我观察了夜空中群星的轨迹。我确信我已有更好的方法，你愿意来加入我的计划吗？

  **第二页**：七颗星星（与梦境呼应）。星洲翻不开这本书（"用 502 了吧"）。
- 二班"神人班"（CG2，全女主）：**星芷**（16℃ 空调房，手指在键盘上飞舞）、**星月**（握试管、云雾缭绕）、**星绝**（教室里卖辣条和二手手机）、**星镜**（戴口罩直勾勾看着人）、黄毛站椅子上高谈阔论。
- 星然画晚霞（梦核+奇幻），主角是唯一看懂的人，她免费给他画一幅。
- 星琪给他一个 `Ciallo～(∠・ω< )⌒★`，主角"心如止水"地提醒自己：她只是要借我之手解除诅咒。
- 午休信息：学校**领导层没几个人**（年级主任办公室只有一个大叔在敲键盘），**没有开学典礼，校长没露面**。
- 星琪讲《星缘》：扫描不出来，物理学管不了它；她能翻开一页，左边一段话、右边一幅星空（几颗星星）。
- 社团时间：星芷教室门口冷风刺骨、门反锁，**要把星芷好感刷到 10 门才开**；里面在解一道她花了 8 年没解出的数学题。主角岔开话题问"鸽子家族能不能召唤鸽子"——**鸽子家族起源**：太爷爷被鸽子啄了，啄通任督二脉，商人身份觉醒，成立"鸽子公司"，家族由此得名。
- 主角点开星脑的**召唤**，白鸽**小白**从窗户飞进来落在手上——"我比你老祖还牛逼"。小白又飞到星颖怀里（"鸽子神助攻"），星颖对它很温柔。

### 2.3 故事的核心谜面（写剧情时的硬约束）

| 谜面 | 已知 | 待解 |
|---|---|---|
| 七颗星 | 梦境七光点、星脑、《星缘》第二页、routes.json 里正好 8 位可攻略角色 | 七星与角色的对应关系、第七颗之后是什么 |
| 《星缘》 | 只有星洋能翻开、能收纳、能强化体质、字迹像他自己 | 谁写的？"我的计划"是什么？为什么是星洋 |
| 星琪的诅咒 | 白化病、蓝发被夺、智商身材受限 | 解除条件（原作明写：**一切起因都来源于《星缘》**） |
| 学校 | 半年建成、半自治、科学家遗产、无校名、无信号、领导层空缺 | 出资的科学家是谁？与天文台废墟什么关系 |
| 星脑 | 8 项数值、4 格背包、无附加功能 | 为什么是统计表？"刀子图案"是什么意思 |
| 鸽子家族 | 太爷爷被啄通任督二脉 | 白鸽为何认人、为何送信 |

---

## 3. 角色表

`data/characters.json` 里已建档的 8 位（数值：好感 / 信任 / `special` 专属字段）：

| id | 名字 | 定位 | special 字段 | 线路形态 |
|---|---|---|---|---|
| `xingqi` | 星琪 | 白毛萝莉，妹妹，白化病，《星缘》持有者，"公主" | `seal_layer`（封印层数） | normal |
| `xingying` | 星颖 | 蓝毛姐姐，佩匕首，武力值高，护卫 | `red_eye_active`（赤瞳） | **blood** |
| `xingjing` | 星镜 | 口罩，诊断/观察 | `diagnosis_reputation` | normal |
| `xingzhi` | 星芷 | 16℃ 空调房，黑客，数学难题 | `cams_hacked`（摄像头） | **digital** |
| `xingyue` | 星月 | 试管、炼金/配方 | `recipes_unlocked` | normal |
| `xingjue` | 星绝 | 教室卖辣条与二手手机 | `trade_count` | normal |
| `xingqi2` | 星淇 | 夜间通行 | `night_pass` | **night** |
| `xingzhou` | 星洲 | 舍友，CS，组织过罢工，无系统只有"知识与智商" | `mobilized`（动员度） | normal |

**尚未建档但原案已出场**（补内容时优先补）：

- **星然**：高马尾，开朗，画晚霞，梦想当美术大师 —— 原案戏份很重，却是 characters.json 里唯一缺失的一班女主。
- **穆老师 / 老牧师**：班主任，坐讲台翘腿玩手机，管得极松。
- **小白**：白鸽，可召唤，喜欢星颖，讨厌被主角摸。
- **志愿者 / 保安 / 黄毛 / 图书管理员 / 学生会成员 / 研究员**：功能 NPC，已在 `data/game/dialogues/` 有对白。

---

## 4. 数值系统

`GameState.PLAYER_DEFAULTS` / `STAT_BOUNDS`（8 项，全部有上下界）：

| 键 | 中文（`ui_text.json`） | 初始 | 范围 |
|---|---|---|---|
| `hp` | HP | 100 | 0–100 |
| `hunger` | 饱食 | 100 | 0–100 |
| `mental` | 精神 | 100 | 0–100 |
| `stamina` | 体力 | 100 | 0–100 |
| `star_energy` | 星之力 | 0 | 0–999 |
| `reputation` | 声誉 | 0 | 0–999 |
| `influence` | 动员度 | 0 | 0–9999 |
| `iq` | IQ | 0 | 0–10 |

**IQ 是双轨的**（`GameState.add_iq(source, value)`），这是原案"上课刷 IQ"的机制化：

```
学术段 academic : 0 → 5.0 封顶（听课、做题、读书）
社会段 social   : 5.0 → 10.0（只在学术段满 5 之后才吃社会经验）
```

`get_iq_segment_text()` 返回 `学术段(0-5)` / `社会段(5-10)`，状态书与调试面板都读它。
原案里 1.0 → 1.8 的成长对应学术段；`IQ_ACADEMIC_CAP = 5.0`。

> 注意：序章 `prologue.json` 的选项里写了 `stat: wisdom` / `stat: charisma`——**这两项不在 PLAYER_DEFAULTS 里**，`add_stat` 会 push_warning 并返回 0。属于 PyGame 版遗留字段，见 §11 待修清单。

---

## 5. 时间系统（双时钟）

`TimeManager.gd` 把**现实时钟**和**游戏时钟**严格分离：

- `real_tick(delta)`：每帧现实时间，供状态计时（`duration_clock: "real"`）
- `game_minute` / `slot_changed` / `day_changed`：游戏内分钟、时段、日期

| 时段 | 分钟区间 |
|---|---|
| `morning` | 360–690（06:00–11:30） |
| `noon` | 690–810（11:30–13:30） |
| `afternoon` | 810–1050（13:30–17:30） |
| `evening` | 1050–1170（17:30–19:30） |
| `night` | 1170–1439（19:30–23:59） |

换算速率 `GAME_MINUTES_PER_REAL_SECOND`：上课 `class` = 0.45，自由 `free` = 1.0（即 1 现实秒 = 1 游戏分钟，24 游戏小时 = 24 现实分钟，与原版一致）。
`skip_to_slot()` / `next_slot()` / `skip_slot(n)` 供调试与剧情跳时段；`next_slot()` 跨过 `night→morning` 时 `day += 1`。

**时段跳转 = 课后结算点**，这是状态系统的挂载点（见下节）。

---

## 6. 状态系统

定义在 `data/status_effects.json`，持有列表在 `GameState.statuses`，计时/结算在 `StatusEffectManager.gd`。

| 状态 | 名称 | category | 时段结束 | 累积 | 对话标签 |
|---|---|---|---|---|---|
| `tired` | 好累 | instant | 清除 | — | `tired` |
| `dirty` | 满身泥 | instant | 清除 | — | `dirty` |
| `headache` | 脑子疼 | persistent | 保留 | +1/时段 | `headache` |
| `drowsy` | 想睡觉 | persistent | 保留 | +1/时段 | `drowsy` |

- `category: instant` → 时段切换时 `clear_on_period_end` 直接移除。
- `category: persistent` → 时段切换时 `level += escalate_per_period`，并触发：
  - `level >= 3` → `forced_sleep_triggered`（强制睡倒）
  - `level >= 4` → `teacher_scold_triggered`（被老师点名）
- `duration` + `duration_clock: real|game` 支持按现实秒或游戏分钟倒计时（`tired` 是 120 现实秒）。
- `get_dialogue_tags()` 把当前状态翻译成对话标签，供 `EventManager` 挑台词变体。

**这就是"上课摸鱼会累 → 星琪会关心你"的机制底座**，不是写死的分支。

---

## 7. 事件系统

`EventManager.gd` 在**四个时机**重新扫描 `data/events.json`：进入新场景 / 时段跳转 / 状态变化 / 对话结束。

条件判断走 `CONDITION_HANDLERS` 字典分发，新增条件类型只改字典：

```
has_status / not_status / time_slot / chapter / flag / not_flag / route /
scene / has_item / stat / affection / trust / buff_level
```

事件按 `priority` 降序取第一个命中（`PRIORITY_MAIN=100` / `CHAR=50` / `AMBIENT=10`），`once: true` 只触发一次，`_recent` 防抖。

**变体按好感档位选择**（现有唯一样例 `ev_classroom_tired_xingqi`）：

```jsonc
{ "id": "ev_classroom_tired_xingqi", "scene": "classroom", "once": false, "priority": 10,
  "conditions": [ { "type": "has_status", "value": "tired" },
                  { "type": "time_slot",  "value": ["morning","noon","afternoon"] } ],
  "variants": [ { "min_affection": 75, "dialogue": "xq_tired_75" },
                { "min_affection": 60, "dialogue": "xq_tired_60" },
                { "min_affection": 40, "dialogue": "xq_tired_40" },
                { "min_affection": 20, "dialogue": "xq_tired_20" },
                { "min_affection":  0, "dialogue": "xq_tired_0"  } ] }
```

台词体在 `data/dialogues/xingqi_common.json`（`xq_tired_0/20/40/60/75` 五档，各带 `on_end` 加好感/加 IQ）。

---

## 8. 线路系统

`data/routes.json` 定义 8 条线，`unlock_affection` 统一 **60**：

| 线路 | 角色 | 形态 | 模块名 |
|---|---|---|---|
| 星琪线 | xingqi | normal | RouteXingqi |
| 星颖线 | xingying | **blood** | RouteXingying |
| 星镜线 | xingjing | normal | RouteXingjing |
| 星芷线 | xingzhi | **digital** | RouteXingzhi |
| 星月线 | xingyue | normal | RouteXingyue |
| 星绝线 | xingjue | normal | RouteXingjue |
| 星淇线 | xingqi2 | **night** | RouteXingqi2 |
| 星洲线 | xingzhou | normal | RouteXingzhou |

`scenes/modules/RouteModule.gd` 是线路基类（`@tool`，`@export var route_id`）：

```
activate() -> on_enter()      进入线路
on_scene(scene_id)            场景级回调
on_day_end()                  日结算
deactivate() -> on_exit()     退出线路
```

`GameState.lock_route(route_id)` 是**互斥锁**：一旦锁定某线，再锁别的线会 push_warning 并返回 false。派生线路模块用 `preload("res://scenes/modules/RouteModule.gd")` 挂载，不写 `class_name`。

**形态系统**（`data/campus_forms.json`）与线路绑定，切换整个校园的观感与敌我集合：

| 形态 | 名称 | tint | 敌人 | NPC 集 | 叠加层 |
|---|---|---|---|---|---|
| normal | 正常 | `#FFFFFF` | 无 | normal_set | — |
| blood | 血色 | `#8B0000` | **有** | hostile_set | vignette_red |
| night | 夜色 | `#1a1a3a` | 无 | night_set | moonlight |
| digital | 数字化 | `#00FFC0` | 无 | data_set | scanline |

`CampusScene.apply_form(form_id)` 立即生效；`current_form` / `current_overlay` 是场景字段。

---

## 9. 代码结构

```
Xingyuan/
├── project.godot                # 1280x720 / canvas_items / keep / gl_compatibility / 8 autoload
├── assets/
│   ├── fonts/simkai.ttf         # 楷体，中文 UI 用
│   └── images/                  # campus_pixel.png（像素校园底图）、YYDS.png、player.jpg…
├── autoload/                    # 全局单例（机制层，零剧情硬编码）
│   ├── GameState.gd             # 唯一真相源：10 项数值 / 角色 / flag / 状态 / 背包 / 章节 / data 装载
│   ├── TimeManager.gd           # 双时钟 + 5 时段 + class/free 速率
│   ├── DialogueManager.gd       # data/dialogues/*.json 的 lines/on_end 播报器
│   ├── StatusEffectManager.gd   # 状态计时 + 时段结算 + 强制睡/点名
│   ├── EventManager.gd          # 四时机扫描 events.json，13 种条件，priority 排序
│   ├── StoryManager.gd          # 节点图运行时：章节/节点/选项/effects/actions
│   ├── MapManager.gd            # 地图运行时：碰撞盒/装饰/触发器/动作分发
│   └── SaveManager.gd           # user://save.json（GameState+Time+Events+Status）
├── scenes/
│   ├── campus/CampusScene.tscn  # 主场景（run/main_scene）
│   ├── campus/CampusScene.gd    # 20KB：建世界、玩家、相机、HUD、触发器、场景队列、smoke
│   ├── modules/RouteModule.gd   # 线路基类
│   ├── minigame/
│   │   └── MinigameLayer.gd     # 1100+ 行：7 种小游戏（catch/dodge/bird/chase/memory/quiz/battle）
│   └── ui/
│       ├── DialogueBox.gd       # 台词/选项按钮/数字键 1-9/空格推进/立绘
│       ├── DebugPanel.gd        # F9 前端开发工具面板
│       ├── MapEditor.gd         # F8 触发器/碰撞箱编辑器（差分保存）
│       └── StatusBook.gd        # B 状态书
├── tools/
│   ├── minigame_smoke.gd        # 玩法层自检（7 条结算路径，--script 直跑）
│   └── integration_smoke.gd     # 接入层自检（挂载/结算/关闭/清空）
└── data/
    ├── game/                    # Godot 版内容图
    │   ├── registry.json        # 4 地图 / 9 章节 / 7 小游戏 注册表
    │   ├── maps/*.json          # 5 张地图（campus_main / main_building / main_building_2f /
    │   │                        #           science_building / classroom_main）
    │   ├── chapters/*.json      # 9 个章节
    │   ├── dialogues/*.json     # 4 个节点图对话
    │   └── map_config.json      # PyGame 版旧地图兼容配置
    ├── dialogues/xingqi_common.json
    └── *.json                   # characters / events / routes / status_effects / items /
                                 # skills / questions / lore_notes / campus_forms / ui_text
```

### 场景间通信（全部走信号，不直接互相调用）

```
MapManager.map_loaded ─────────────► CampusScene._on_map_loaded      重建视觉
DebugPanel.request_minigame ───────► CampusScene.start_minigame      挂载小游戏
MinigameLayer.finished ────────────► CampusScene._on_minigame_finished 结算回写数值
MinigameLayer.closed ──────────────► CampusScene._on_minigame_closed   清空引用
MapManager.action_requested ───────► CampusScene._on_map_action      触发器动作
StoryManager.action_scene_requested► CampusScene._on_story_action    章节要求切场景
StoryManager.chapter_started ──────► CampusScene._on_story_chapter_started
StoryManager.node_entered ─────────► CampusScene._on_story_node_entered → DialogueBox.show_node
StoryManager.chapter_finished ─────► CampusScene._on_story_finished  回地图
DialogueBox.node_selected ─────────► CampusScene._on_story_node_selected → StoryManager.choose_option
EventManager.event_fired ──────────► CampusScene._on_event_fired     播事件台词
```

`_scene_queue` + `_call_deferred_queue` 保证"对话里要求切场景"不会在信号回调中途重建世界（延迟到帧末执行）。

### 关键常量（`CampusScene.gd`）

| 常量 | 值 | 含义 |
|---|---|---|
| `PLAYER_SPEED` | 250.0 | 基础移速（px/s） |
| `SPRINT_SPEED` | 460.0 | Shift 疾跑 |
| `SPRINT_TIRED_SECONDS` | 30.0 | 连续疾跑多久施加 `tired` |
| `STAMINA_DRAIN` / `STAMINA_REGEN` | 8 / 12 | 体力消耗与回复 |
| `IQ_ACADEMIC_CAP` | 5.0 | 学术段封顶（GameState） |

玩家碰撞体 `RectangleShape2D(26, 46)`，贴图 `assets/images/player_top.png`（42×58 描边立牌）缩放到 46px 高，位置下移 3px 对齐脚底。

---

## 10. 三大标识符协议

这是 `图纸.md` 里"所有模块的各个部分使用统一的公开标识符或内部标识符"的落地。**任何新增内容都必须遵守**，否则跨模块唤起会断。

### 10.1 PublicID（公开标识符）`category:name`

跨模块跳转用。三种 category：

- `chapter:prologue` → 章节
- `map:campus_main` → 地图
- `minigame:catch` → 小游戏

`StoryManager._clean_ref(ref, prefix)` 会容忍 `"chapter:chapter:prologue"` 这种双前缀（地图 JSON 里现在就是这么写的），但**新内容请只写单前缀**。

### 10.2 InternalID（内部标识符）

只在单个 JSON 文件内部有效：章节里的 `n1 / choice / n5a`、对话图里的 `start / senpai_1 / choice_node`。

### 10.3 FileID（文件标识符）`type/相对路径`

指向资源文件，`type ∈ {bg, sprite, bgm, cg}`：

- `bg/school_gate` → `assets/backgrounds/school_gate.png|jpg`
- `sprite/hero_default` → `assets/sprites/hero_default.png`
- `bgm/main_theme` → `assets/bgm/main_theme.mp3|ogg|wav`
- `cg/open01` → `assets/cg/open01.png`

**缺失时回退占位**：立绘回退 `assets/images/player.jpg`，背景回退地图 `background_image` 或 `YYDS.png`，纯色兜底 `background_color`。所以内容可以先写完再补美术，游戏不会崩。

---

## 11. 数据协议

### 11.1 `data/game/registry.json`

```jsonc
{
  "maps":      [ { "id": "campus_main", "file": "maps/campus_main.json" } ],
  "chapters":  [ { "id": "prologue", "file": "chapters/prologue.json",
                   "next": "map:campus_main", "start_map": "campus_main", "return_to": "map" } ],
  "minigames": [ { "id": "catch", "config": { "target_score": 30, "spawn_interval": 45 } } ]
}
```

现有：**4 张注册地图**（`campus_main` / `main_building` / `science_building` / `classroom_main`）、**9 个章节**、**7 个小游戏**。
`main_building_2f.json` 已存在但**未注册**（见待办）。

### 11.2 地图 JSON `data/game/maps/*.json`

```jsonc
{
  "id": "campus_main",
  "name": "星缘学院 · 主校园",
  "layer": "校园 · 主地图 · 第一层",   // 左上角场景层级小字
  "world_size": [2400, 1600],          // 世界边界（px）
  "spawn": [600, 900],                 // 出生点
  "background_color": [50, 150, 50],   // 无底图时的纯色
  "background_image": "res://assets/images/campus_pixel.png",
  "background_rects": [],              // 色块（道路/花圃）
  "decorations": [ { "type": "circle", "center": [260,160], "radius": 70, "color": [88,142,106] } ],
  "collision_boxes": [ [x, y, w, h] ], // 碰撞箱，玩家不可穿
  "buildings": [],                     // 程序化生成墙体/入口
  "triggers": [ {
      "id": "trig_greeting_gate",
      "rect": [600, 160, 80, 60],
      "label": "热心志愿者",
      "kind": "trigger",               // trigger | npc
      "active": true,                  // false = 冻结且隐藏
      "repeatable": false,             // 一次性 or 可反复
      "actions": [
        { "type": "chapter", "id": "chapter:greeting_gate" },
        { "type": "mark_triggered", "id": "trig_greeting_gate" }
      ]
  } ]
}
```

现有 5 张地图：

| 地图 | 尺寸 | 碰撞箱 | 触发器 | 备注 |
|---|---|---|---|---|
| `campus_main` | 2400×1600 | 19 | 11 | 主校园；含 7 个小游戏入口、星芷、start_class_selfintroduce |
| `main_building` | 1280×720 | 4 | 5 | 教学楼走廊：出口、图书管理员、学生会、101/102 教室门 |
| `main_building_2f` | 1280×720 | 6 | 6 | 二楼：书架×3、阅览桌、图书管理员（**未注册**） |
| `science_building` | 1280×720 | 0 | 2 | 实验楼：出口、研究员（**无碰撞箱**） |
| `classroom_main` | 1280×720 | 8 | 3 | 教室：陈/林/徐三位同学 |

### 11.3 章节 JSON `data/game/chapters/*.json`

```jsonc
{
  "id": "prologue",
  "title": "序章 · 相遇的校园",
  "start_node": "n1",
  "next": "map:campus_main",     // 章节结束后去哪；空=回原地图
  "return_to": "map",
  "nodes": {
    "n1": {
      "speaker": "旁白",
      "portrait": null,           // FileID，不写=不变
      "background": "bg/school_gate",
      "bgm": null,
      "cg": null,                 // 有值时停用立绘
      "text": "……",
      "next": "n2",
      "on_enter": [ { "type": "stats_enable" },
                    { "type": "stat", "op": "set", "stat": "hp", "value": 100 } ]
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

`next: null` = 章节结尾。选项里 `next: null` = 跳过整章。

### 11.4 动作类型表（`actions` / `effects` / `on_enter` 通用）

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
| `stats_enable` | 解锁数值面板 | — | StoryManager（no-op，标记用） |
| `flag` / `set_flag` | 写分支 | `key`/`flag`, `value` | StoryManager |
| `add_affection` / `add_trust` | 改好感/信任 | `char`, `value` | StoryManager |
| `add_stat` / `add_iq` | 改数值/加 IQ | `stat`/`source`, `value` | StoryManager |
| `add_status` / `remove_status` | 加/去状态 | `status` | StatusEffectManager |
| `add_item` | 加物品 | `item`, `value` | GameState |
| `mark_triggered` | 标记触发器已触发 | `id` | StoryManager |
| `trigger_active` | 设置触发器活动/冻结 | `id`, `active` | MapManager |
| `lock_route` | 锁定线路 | `route` | DialogueManager |
| `set_chapter` | 改章节号 | `value` | DialogueManager |

**扩展点**：`StoryManager._apply_effects()` 的 `match kind` 加一支；需要场景参与的加到 `MapManager.apply_actions()` 的转发表 + `CampusScene._on_map_action()`。

### 11.5 对话图 JSON `data/game/dialogues/*.json`

结构同章节（`start_node` + `nodes`），但**没有 `next`**，只作为"事件台词/地图闲聊"被 `StoryManager.play_graph()` 唤起。现有：`librarian` / `greeting` / `council_member` / `researcher`。

### 11.6 事件台词 `data/dialogues/xingqi_common.json`

```jsonc
{
  "xq_tired_40": {
    "lines": [ { "speaker": "星琪", "text": "……" } ],
    "on_end": [ { "type": "add_affection", "char": "xingqi", "value": 2 },
                { "type": "add_iq", "source": "academic", "value": 0.1 } ]
  }
}
```

`DialogueManager.EFFECT_HANDLERS` 支持：`add_affection / add_trust / add_stat / add_iq / set_flag / add_status / remove_status / add_item / lock_route / set_chapter`。

### 11.7 其他数据文件

| 文件 | 内容 | 现状 |
|---|---|---|
| `characters.json` | 8 位角色 + special | 缺星然、老牧师 |
| `routes.json` | 8 条线，unlock 60 | 模块 `RouteXxx` 未实现 |
| `campus_forms.json` | 4 形态 | 已接 `apply_form()` |
| `status_effects.json` | 4 状态 | 已接 |
| `skills.json` | `basic_strike`（8 伤/0.4cd/6 体力）、`red_eye`（星颖，8 星力/秒） | **未接战斗** |
| `items.json` | `bread`（+15 饱食）、`bandage`（+10 HP） | 有数据无 UI |
| `questions.json` | 3 难度（study/normal/casual） | **题库全空** |
| `lore_notes.json` | 前日谈·鸽子家族（解锁条件：章节≥2 且 flag `met_xingying_sister`） | `pages` 空 |
| `ui_text.json` | 全部 UI 文案 + 8 项数值标签 | 已接 |

---

## 12. 存档

`SaveManager.gd` → `Storage.path("save.json")`。落盘位置**不写死**，由 `Storage` 单例启动时探测（见 §13.7）：

| 优先级 | 位置 | 说明 |
|---|---|---|
| 1 | `$XINGYUAN_DATA_DIR` | 环境变量指定，测试/便携场景用 |
| 2 | `user://`（`%APPDATA%\Godot\app_userdata\星缘\`） | 正常情况 |
| 3 | `res://user_data/`（项目内） | `user://` 不可写时回落，**本机实测走的就是这条** |
| 4 | `<引擎exe目录>/user_data/` | 只读介质时的最后选择 |

启动日志会打印实际目录：`[Storage] 数据目录 = <路径>（回落：<原因>）`。

```jsonc
{
  "version": 1,
  "timestamp": { ... },
  "game_state":    { "player": {...}, "chars": {...}, "flags": {...}, "statuses": [...],
                     "current_route": "", "inventory": {...}, "chapter": 1 },
  "time":          { "day": 1, "minutes_of_day": 360, "mode": "free" },
  "events":        { "fired": {...}, ... },
  "status_effects":{ "timers": {...}, "levels": {...} }
}
```

单档位（不是 PyGame 版的 10 槽）。`from_dict()` 全部做了类型校验与默认值回填，读坏档不会崩。

`SaveManager` 现在只有四个入口，全部走 `Storage`，不直接碰 `FileAccess`：

```gdscript
func save_game() -> bool          # Storage.write_text("save.json", JSON.stringify(...))
func load_game() -> bool          # Storage.exists → Storage.read_text
func has_save() -> bool           # Storage.exists("save.json")
func delete_save() -> bool        # Storage.remove("save.json")
```

> 与原版差异：PyGame 版启动时 `clear_player_profile()` **清空进度**；Godot 版**不清空**，`has_save()` 可判存在。若要做"标题页新游戏/读档"分流，需在主场景启动处读 `has_save()`。

---

## 13. 前端开发工具（本项目的重点之一）

### 13.1 F9 开发面板 `scenes/ui/DebugPanel.gd`

- **实时遥测**：FPS、渲染方式、内存、Godot 版本、日期/时段/时钟、速率、当前场景/形态、IQ（含学术/社会段）、状态列表、**当前剧情 ID/节点/选项数**、**当前地图 ID/触发器数**
- **状态**：施加 tired/headache/drowsy、移除 tired、清空全部
- **关系**：星琪好感/信任 +20、IQ 学术/社会 +0.5
- **场景**：进教室/操场；**形态**：normal/blood/night/digital 一键切
- **时间**：下一时段、上课速率 0.45、自由速率 1.0、暂停/继续
- **剧情直达**：`prologue`、`greeting_gate`、`librarian_talk`、`council_talk`、`researcher_talk`、`start_class_selfintroduce`；对话 `greeting`、`librarian`
- **地图直达**：`campus_main`、`main_building`、`science_building`、`classroom_main`、`main_building_2f`
- **小游戏直达**：`catch`/`dodge`/`bird`/`chase`/`memory`/`quiz`/`battle` 七个按钮，走 `request_minigame` 信号 → `CampusScene.start_minigame()`
- **数据**：重载剧情/地图（热重载）、保存/读取存档、重置运行时、运行链路自检
- **地图编辑**：F8 开关、保存编辑、读取编辑、重建像素地图、导出像素地图 PNG

**原则**：工具层只调公开接口（`GameState` / `TimeManager` / `StatusEffectManager` / `StoryManager` / `MapManager`），**不在工具里复制规则**。加规则只改单例。

### 13.2 F8 地图编辑器 `scenes/ui/MapEditor.gd`（770 行）

**一句话**：在游戏里直接框选地图区域，当场决定它是**碰撞箱**还是**触发器**，改完立刻能走。

#### 操作表

| 输入 | 作用 |
|---|---|
| `F8` | 显示 / 隐藏编辑器（退出时自动把改动写回运行时地图） |
| `1` | 画笔 = 触发器（青色框） |
| `2` | 画笔 = 碰撞箱（橙色框） |
| 左键拖拽空白处 | 拉出一个**新矩形**，松手即按当前画笔类型落库 |
| 左键点中已有框 | **选中**；按住拖动 = 整体平移（松手 `apply_to_map()` 生效） |
| 右键点中 | 删除该框 |
| `T` | **改判类型**：选中的触发器 ↔ 碰撞箱，矩形位置尺寸不变 |
| `E` | 打开属性面板（见下） |
| `D` | 复制选中框（偏移 `COPY_OFFSET = 16` 像素） |
| `Del` / `Backspace` | 删除选中框 |
| `Esc` | 有属性窗先关窗，否则取消选中 |

**属性面板**（`E`）：类型下拉（`trigger` / `collision`）、标签、`active`、`repeat`、`actions`（JSON 文本，逐行一个 `"map:xxx"` / `"chapter:xxx"` / `"stat:hp:add:10"` …）、触发器 ID 只读展示、`x / y / w / h` 四个数值框可直接输入精确坐标；底部三个按钮「删除 / 复制 / 应用」。

#### 为什么「拖一下就成两类」

同一个矩形对象只是挂了 `kind` 字段，落库时分别进 `add_triggers` 或 `add_boxes`。`convert_selected_to(target_kind)` 的做法是「先从原集合移除、再以新类型重建」，所以**不会出现同一块区域既是墙又是触发点**的脏数据。这条对玩法很关键：一堵墙改成门前触发器，玩家走过去的瞬间就不会被卡住。

#### 三类矩形（编辑器内部模型）

| 集合 | 含义 | 存法 |
|---|---|---|
| `_base_triggers` / `_base_boxes` | `bind_map()` 时对**运行时地图**拍下的快照 | 内存副本，`duplicate(true)` |
| `_add_triggers` / `_add_boxes` | 本轮新增的框 | 差分文件 |
| `_del_triggers` / `_del_boxes` | 本轮删掉的原有框（按 id / 索引记录） | 差分文件 |

> **踩过的坑（已在 2026-12-12 修）**：早期 `current_triggers()` 直接遍历 `MapManager.get_triggers()`，而 `apply_to_map()` 又把 `current_triggers()` 写回同一个字典，于是每建一个框计数就 +2（11 → 13）。改成遍历**基底快照**后恢复正常（11 → 12）。写编辑器类代码时，**"读运行时状态 + 写回运行时状态"必须中间隔一层快照**。

#### 差分持久化

- 路径：`user://map_edits/<map_id>.json`
- 结构：`{"add_triggers": [...], "add_boxes": [...], "del_triggers": [...], "del_boxes": [...]}`
- **绝不改动 `res://data/game/maps/*.json`** —— 这是「保留原有文件夹」的硬要求，编辑器只做叠加层
- `export_full_map()` 导出基底 + 差分合并后的完整地图，供人工审阅或转正

#### 程序化 API（给自检和工具用）

```gdscript
create_rect(r: Rect2, as_trigger: bool) -> Dictionary   # 建矩形并选中，返回 get_selection()
convert_selected_to(target_kind: String) -> bool        # "trigger" / "box"
select_trigger(id: String) -> bool
select_box(idx: int) -> bool
resize_selected(r: Rect2) -> bool
get_selection() -> Dictionary                            # {kind, id/index, rect, label, actions}
selection_hint() -> String                               # HUD 提示文案
```

信号：`changed()`、`saved(map_id)`、`rects_changed()`、`selection_changed(info: Dictionary)`。`CampusScene` 接 `selection_changed` 在 HUD 上实时提示「已选：触发器 xxx（Rect）· T 改判类型」。

### 13.3 链路自检 `run_smoke_test()`

```powershell
& "..\tools\Godot4.7.2\Godot_v4.7.2-stable_win64_console.exe" --path "C:\Files\XingyuanProject\Xingyuan" --smoke
```

启动后自动走一遍：地图加载 → 章节推进 → 选项 → 状态施加 → 存档写入/读取，通过打印 `[SMOKE] RESULT: PASS`，失败退出码 1。

### 13.4 小游戏双层自检（新增）

小游戏是「交互型」逻辑，光看编译通过说明不了什么，所以做了两层：

```powershell
# 第一层：玩法层。逐个 start + 逐帧推进，模拟玩家操作直到结算
& "..\tools\Godot4.7.2\Godot_v4.7.2-stable_win64_console.exe" --headless `
  --path "C:\Files\XingyuanProject\Xingyuan" --script res://tools/minigame_smoke.gd

# 第二层：接入层。加载主场景 → 调 start_minigame → 推进 → _close，验证挂载/关闭/清空
& "..\tools\Godot4.7.2\Godot_v4.7.2-stable_win64_console.exe" --headless `
  --path "C:\Files\XingyuanProject\Xingyuan" --script res://tools/integration_smoke.gd
```

`minigame_smoke.gd` 里的 `_cheat()` 是**故意留的作弊钩子**：`chase` 直接把玩家瞬移到鸽子身上、`memory` 把输入相位填成正确答案、`quiz` 直接点正确选项、`battle` 每帧强制劈砍、`bird` 在低位强制拍翅。目的是把 7 条结算路径都跑一遍（不依赖人肉操作），而不是验证手感。

两层都打印 `RESULT: PASS` / `FAIL`，失败退出码 1，可直接进 CI。

### 13.5 F7 剧情节点编辑器 `scenes/ui/StoryEditor.gd`（679 行）

**一句话**：不碰 JSON，在游戏里现编章节剧情、台词、选项和分支效果，存完立刻能跑。

#### 布局

```
┌──────────────────────────────────────────────────────────────┐
│ 剧情节点编辑器      [新建图…] [保存(F7 关)]  · 状态行          │
├────────────┬──────────────┬──────────────────────────────────┤
│ 图列表      │ 节点列表      │ 节点编辑区                        │
│ 章节 /      │ n1 开场      │ 说话人[____] 立绘[____] 背景[____] │
│ 对话图      │ n2 问候      │ 台词： [多行文本框]                │
│ （ItemList）│ （ItemList） │ 下一节点 [下拉]                    │
│            │ [+ 新节点]    │ 进入时执行 effects：[多行]         │
│            │ [- 删除节点]  │ 选项列表：[+ 加选项] [- 删除]      │
│            │ [设为起始]    │   ├ 文本[____] 跳到[下拉] 效果[__] │
│            │              │ [应用修改] [保存] [试玩] [写回 res://] │
└────────────┴──────────────┴──────────────────────────────────┘
```

#### 能编辑的字段

| 字段 | 类型 | 说明 |
|---|---|---|
| `speaker` | LineEdit | 说话人显示名，空 = 旁白 |
| `portrait` | LineEdit | 立绘 FileID（`sprite/xingqi.png` 或纯文件名，缺失回退占位） |
| `background` | LineEdit | 背景 FileID（`bg/classroom.png`） |
| `text` | TextEdit | 正文，多行，`\n` 允许 |
| `next` | OptionButton | 下一节点 id，选项来自当前图内全部节点 + `（结束）` |
| `on_enter` | TextEdit | 进入本节点时执行的效果，一行一条 |
| `options[]` | 动态行 | 每行：`text` / `next` / `effects`；支持增删单行 |
| `start` | 按钮 | 「设为起始」把当前节点写入 `doc["start"]` |

#### effects 语法（与 `StoryManager._apply_effects` 完全一致）

```
add_affection:xingqi:20
add_trust:xingqi:10
add_stat:hp:-15
add_iq:academic:0.5
add_status:tired
remove_status:tired
add_item:bread:1
set_flag:met_xingqi:true
flag:chapter_one_done
```

一行一条，`StoryManager` 侧已全部实现，编辑器只是写文本，**不在编辑器里复制规则**。

#### 保存 = 覆盖层，不是改源文件

- `保存` → 写 `user://story_edits/<graph_id>.json`，内容 `{"kind": "chapter|dialogue", "id": "<graph_id>", "doc": {…}}`
- 写完立刻 `StoryManager.load_game_data()`；`_apply_story_overlays()` 会把目录下所有覆盖层**贴回内存**，同名覆盖内建数据
- 于是 `F9 → 剧情直达` 点下去跑的就是你刚编的版本，**不用重启、不用改 `res://`**
- `写回 res://` 是显式的「转正」动作：把 `_doc` 覆写进 `data/game/chapters/*.json` 或 `data/game/dialogues/*.json`。默认不用它，因为它会动原始数据文件
- `丢弃当前图的覆盖层`（F9 面板）：删掉对应 `user://story_edits/*.json` 并重载，回到内建剧情

#### StoryManager 侧新增接口

```gdscript
const EDIT_DIR := "user://story_edits"
var overlays: Dictionary = {}          # graph_id -> "chapter" | "dialogue"

func _apply_story_overlays() -> void   # load_game_data() 末尾自动调用
func has_overlay(graph_id: String) -> bool
func get_overlay_count() -> int
func drop_overlay(graph_id: String) -> bool
```

#### 快捷键与入口

- `F7` 显隐（`StoryEditor._unhandled_input` 内处理，`layer = 60` 压在 HUD 与对话框之上）
- F9 面板 → 「剧情编辑器 / Story Editor」→ 「编辑剧情节点（F7）」
- F9 面板 → 「丢弃当前图的覆盖层」

### 13.6 编辑器链路自检 `--editor-smoke`

两个编辑器都是「拖一下就改数据」的类型，光编译通过不算数，所以补了一条端到端断言：

```powershell
& "..\tools\Godot4.7.2\Godot_v4.7.2-stable_win64_console.exe" --headless `
  --path "C:\Files\XingyuanProject\Xingyuan" --editor-smoke
```

> 不再需要改 `$env:APPDATA`。写入路径统一走 `Storage`（§13.7），`user://` 不可写时自动回落到项目内 `user_data/`。

它跑两段：

1. **地图段**：`create_rect(Rect2, true)` 建矩形 → `convert_selected_to("box")` 改判 → `select_box(0)` 选中 → `save_edits()` 落盘 → 清空后重新加载验证
2. **剧情段**：伪造 `smoke_story` 章节写 `_save_payload()` → `StoryManager.load_game_data()` → 断言 `has_overlay("smoke_story")` 且 `chapters.has("smoke_story")` → `drop_overlay()` → 断言已移除

PASS 输出：

```
[EDITOR] chain: map rect -> convert -> save -> story node -> overlay
[EDITOR] rect_ok=true convert_ok=true select_ok=true new_id=edit_trigger_707440
[EDITOR] map_save_ok=true path=C:/Files/XingyuanProject/Xingyuan/user_data/map_edits/campus_main.json
[EDITOR] story_save_ok=true overlay_applied=true
[EDITOR] overlay_dropped=true
[EDITOR] RESULT: PASS
```

### 13.7 存储层 `autoload/Storage.gd`（161 行）

原问题：本机（以及部分受限环境）对 `user://` 的任何写入都返回 `ERR_CANT_OPEN(12)`，导致存档、地图编辑、剧情覆盖层**全部静默失败**。以前靠外部改 `$env:APPDATA` 绕过，一换机器/一换 shell 就复发。

修法：把「写到哪」变成**启动时探测一次**的全局决策，业务代码只认相对路径。

```gdscript
# 探测链：XINGYUAN_DATA_DIR → user:// → res://user_data → <exe>/user_data → user://
# 判据是「真的写一个探针文件再删掉」，DirAccess.dir_exists() 会误报可写
[Storage] 数据目录 = C:/Files/XingyuanProject/Xingyuan/user_data（回落：user:// 不可写（error 12），改用项目内 user_data）
```

| API | 返回 | 说明 |
|---|---|---|
| `path(rel)` | `String` | 相对路径 → 绝对路径；已带 `res://`/`user://`/`X:/` 的原样返回 |
| `ensure_dir(rel)` | `bool` | 递归建目录 |
| `write_text(rel, text)` | `bool` | UTF-8 写文件，自动建父目录 |
| `read_text(rel)` | `String` | 读不到返回 `""`，不抛错 |
| `exists(rel)` | `bool` | |
| `remove(rel)` | `bool` | |
| `list_files(rel, ext="")` | `Array` | 已排序，`ext` 形如 `".json"` |
| `display(rel)` | `String` | 回落时给绝对路径，否则 `user://` + rel（给 UI 文案用） |
| `migrate(old_rel)` | `bool` | 把老 `user://` 里的文件搬到新目录 |

`Storage` 是 `project.godot` 里**第一个** autoload，其余单例的 `_ready()` 里就能直接用。

已改造成走 `Storage` 的调用点（全项目 `user://` 直接引用已清零）：

| 文件 | 改动 |
|---|---|
| `autoload/SaveManager.gd` | 整文件重写，4 个入口全走 `Storage` |
| `autoload/StoryManager.gd` | `EDIT_DIR = "story_edits"`（相对）；覆盖层扫描改 `Storage.list_files` + `read_text`；`drop_overlay` 改 `Storage.remove`；新增 `get_overlay_path()` |
| `scenes/ui/MapEditor.gd` | `_edit_path()` / `load_edits()` / `save_edits()` / `export_full_map()` 全改 `Storage` |
| `scenes/ui/StoryEditor.gd` | `_save_payload()` 改 `Storage.write_text`，失败时状态栏显示绝对路径 |
| `scenes/campus/CampusScene.gd` | 两处保存提示改 `Storage.display(...)` |

> **踩坑**：把常量从 `"user://story_edits"` 改成相对 `"story_edits"` 后，`StoryEditor._save_payload()` 里那条旧的 `FileAccess.open(EDIT_DIR + ...)` 还在，于是文件写到了引擎 CWD 而不是 `Storage` 目录，`--editor-smoke` 表现为 `overlay_applied=false`。**改常量必须同步 grep 所有使用点。**

---

### 13.8 截图自检 `--shot` / `--shot-editors`

编辑器是纯 GUI 的东西，`--editor-smoke` 只能证明"数据写对了"，证明不了"画出来了、按钮在位置上"。所以另开两条截图通道：跑起来 → 等若干帧 → `get_viewport().get_texture().get_image().save_png()` → 退出。产物落在 `C:/Files/XingyuanProject/tools/`（已 gitignore 的临时目录之外，看的时候直接开）。

```powershell
# 主场景一张
& "..\tools\Godot4.7.2\Godot_v4.7.2-stable_win64_console.exe" `
  --path "C:\Files\XingyuanProject\Xingyuan" --shot
# 两个编辑器各一张
& "..\tools\Godot4.7.2\Godot_v4.7.2-stable_win64_console.exe" `
  --path "C:\Files\XingyuanProject\Xingyuan" --shot-editors
```

| 开关 | 函数 | 产物 | 抓什么 |
|---|---|---|---|
| `--shot` | `CampusScene.run_shot()` | `shot_campus.png` | 地图 + HUD + 对话框首帧 |
| `--shot-editors` | `CampusScene.run_editor_shot()` | `shot_story_editor.png`、`shot_map_editor.png` | F7 剧情编辑器、F8 地图编辑器 |

`run_editor_shot()` 的顺序是：等 90 帧（让地图和对话框初始化完）→ `_on_request_story_editor()` 开 F7 → 等 20 帧 → 存档 → 再 `_on_request_story_editor()` 关掉 → `_on_request_editor_toggle()` 开 F8 → 等 20 帧 → 存档 → `quit()`。辅助函数 `_save_shot(file_name)` 只管拼路径 + 存图 + 打一行 `[SHOT] <path> <w>x<h>`。

> **踩坑**：不能拿 `-s res://tools/xxx.gd`（`extends SceneTree`）去截编辑器。一是 `-s` 只认项目内脚本，放仓库根的 `tools/` 会 `File not found`；二是 headless 下 `get_root().get_viewport().get_texture()` 返回 `null`，根本没有渲染目标。截图必须走**游戏内 CLI 分支**，让主场景自己活着渲染。另外 headless 下 `-s` 脚本抛错后不会自动 `quit()`，命令会一直挂到 300 秒超时并把 pwsh 会话一起重置 —— 一定加超时或改用 CLI 分支。

截图验收清单（改 UI 后照着看）：

1. 底图是不是 `campus_restyle.png` 的柔光 gal 风，上下有没有露黑边
2. HUD 五区（左上数值 / 右上提示 / 底部对话框 / 左下按键条 / 中部小游戏层）有没有互相压字
3. 右上角提示是否含「F9 面板 · F8 地图 · F7 剧情」三件套
4. F7 左列是否 13 项（9 章节 + 4 对话图），中列是否列出起始节点，右列字段是否齐全
5. F8 顶部提示条是否列出 `1/2 画笔 · 拖拽建框 · T 改判 · E 属性 · D 复制 · Del 删除 · Esc 取消`

### 13.9 编辑器视觉层与层级约定

两个编辑器刚做出来时是"能改数据但看不见"：F7 面板半透明、底下的地图和 HUD 全透上来，输入框默认边框在深色底上等于没有；F8 的顶部提示条与主 HUD 的按键条内容完全重复，屏幕上并排刷两行一模一样的字。这一节记录修法的**规则**，以后加 UI 照着办。

#### 画布层级（CanvasLayer）

| 层 | 谁 | 为什么是这个数 |
|---|---|---|
| 60 | `StoryEditor` | 剧情编辑器是**模态工作区**，编辑期间它就是屏幕的主角，不能有对话框压在它上面 |
| 55 | `MapEditor._ui`（含属性面板 `AcceptDialog`） | 拖框时属性面板要能盖住 HUD 与对话框，否则改数值时被台词挡住 |
| 50 | `DialogueBox` | 台词永远压在游戏画面之上 |
| 40 | `StatusBook`（B 键） | |
| 20 | `DebugPanel`（F9） | 开发面板不抢焦点，允许被对话框盖 |

> 改层级前先想清楚"谁被谁盖住是合理的"。**模态编辑器 > 对话框 > 状态书 > 开发面板**，这条顺序不要乱调。

#### 深色底板（`_root` 的 StyleBoxFlat）

```gdscript
var backdrop := StyleBoxFlat.new()
backdrop.bg_color = Color(0.075, 0.075, 0.105, 0.985)   # 近乎不透明
backdrop.set_corner_radius_all(14)
backdrop.set_border_width_all(1)
backdrop.border_color = Color(0.62, 0.72, 0.96, 0.35)
backdrop.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
backdrop.shadow_size = 18
backdrop.set_content_margin_all(16)
_root.add_theme_stylebox_override("panel", backdrop)
```

不透明是关键：编辑器面板一旦半透明，底下的地图花纹会和表格线混在一起，读数字要费眼睛。外框留 24px（原 40px）边距，既不贴屏幕边，又给内容多留 32px 宽。

#### 输入框补样式 `_style_input(c, tall)`

Godot 默认主题的 `LineEdit` / `TextEdit` 在深色底上只有一条极淡的 1px 边框，实测**整片看起来是黑的，用户找不到哪里能输入**。统一补：

| 状态 | `bg_color` | `border_color` | 其它 |
|---|---|---|---|
| normal | `(0.13, 0.14, 0.19)` | `(0.42, 0.48, 0.66, 0.55)` | 圆角 6、内边距 6、字色 `(0.95,0.96,1.0)` |
| focus | `(0.16, 0.18, 0.24)` | `(0.55, 0.78, 1.0, 0.95)` | 蓝边一出现就知道光标在哪 |

`tall=false` 时 `custom_minimum_size.y = 32`（单行），`tall=true` 时不改高度（多行文本框自己会撑开）。调用处集中在 `_build()` 末尾，新增输入框记得**加进那两个数组**，否则新控件会退回隐形边框。

> 这条同样是通用规则：**任何深色面板上的输入控件都要显式给 `normal` + `focus` 两个 StyleBox**，别指望默认主题。

#### HUD 提示去重

F8 编辑中曾同时写 `_hint_label`（24,103 蓝）和 `_editor_hint`（24,178 青），两行文案一字不差。现在的约定是：

- **编辑中**：`_hint_label.text = ""`，操作指令只由 `_editor_hint`（青色那行）承担
- **退出编辑**：`_hint_label.text = "地图编辑已关闭"`，告诉用户刚才那套指令失效了

一句话规则：**同一块屏幕上，同一句话只允许出现一次**；状态切换时旧提示必须被清掉或改写，不能留着变成噪音。

## 14. 运行

**三种启动方式，任选一种：**

| 方式 | 位置 | 说明 |
|---|---|---|
| **启动器（首选）** | 项目根 `启动星缘.exe`、`启动星缘.lnk`、桌面 `星缘.lnk` | 本地 `csc` 编出的小启动器（65 KB，无数字签名也无 Zone.Identifier），内部 `CreateProcess` 直接拉起 Godot。**不触发 SmartScreen**，无控制台窗口 |
| 批处理 | `启动星缘.bat` | 保留作兼容。纯 ASCII 内容 + GBK 编码 + `Start-Process`；若系统 `.bat` 文件类型描述被改坏（弹窗显示 `文件类型：@@FileType@@`）仍可能被拦一次 |
| 手动 | 见下 | 排查用 |

> **启动器源码**：`tools/launcher_win/Launcher.cs`（+ `xingyuan.ico`）。重新编译：
> ```powershell
> & "C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /target:winexe /optimize+ `
>   /win32icon:"tools\launcher_win\xingyuan.ico" /out:"启动星缘.exe" "tools\launcher_win\Launcher.cs"
> ```
> 传 `--debug` 时改用 console 版引擎，能看到完整 stdout。

```powershell
# 图形版
.\启动星缘.bat

# 控制台排错（完整 stdout/stderr，报错首选）
.\启动星缘_调试.bat

# 手动直调引擎
& ".\tools\Godot4.7.2\Godot_v4.7.2-stable_win64.exe" --path "C:\Files\XingyuanProject\Xingyuan"

# 无头自检（不开窗口，只跑 smoke 断言）
& ".\tools\Godot4.7.2\Godot_v4.7.2-stable_win64_console.exe" --headless --path "C:\Files\XingyuanProject\Xingyuan" --smoke
```

### 关于「目前无法访问 SmartScreen」蓝屏弹窗（已解决）

弹窗原文：

> 目前无法访问 SmartScreen
> 检查你的 Internet 连接。无法访问 Microsoft Defender SmartScreen，因此无法帮助你确定是否可以运行此应用。
> 文件类型：@@FileType@@
> 应用：启动星缘.bat

**成因（三件事叠一起，没有一件是「病毒」）**：

1. 双击 `.bat` 时走的是 `ShellExecute` 路径，Windows 会先问 SmartScreen「这个文件能不能跑」。
2. 本机到 `github.com` / MS 校验服务的连接被重置（同 §2 的网络限制），SmartScreen **连不上服务器**，只能降级成「无法访问 → 你自己决定」。
3. `文件类型：@@FileType@@` 是**系统里的 `.bat` 文件类型描述被改坏了**（注册表 `HKCR\batfile` 的默认值本该是「Windows 批处理文件」），Windows 只能把未解析的占位符原样打出来。所以它连自己是什么文件都说不清，更没法给判定。

**现在怎么绕过去——用 `启动星缘.exe`，不要双击 `.bat`**：

| 入口 | 是否会弹 SmartScreen | 说明 |
|---|---|---|
| `启动星缘.exe` / `启动星缘.lnk` / 桌面 `星缘.lnk` | **不弹** | 本机 `csc.exe` 编译的 .NET 窗口程序（66048 B），无 Zone.Identifier（不是下载来的，没有「来自 Internet」标记），内部直接 `Process.Start` 拉起 Godot。**首选** |
| `启动星缘.bat` | 可能弹 | 保留仅作兼容/排错。文件类型关联坏掉时必然弹 |
| 手动命令行 | 不弹 | 见下方命令 |

已做的动作：`Get-Item -Stream Zone.Identifier` 复查 `启动星缘.bat` / `.exe` / `.lnk` / `启动星缘_调试.bat` 四个文件，**全部 `MOTW=False`**（无网络来源标记），并额外跑了一次 `Unblock-File` 兜底。

**如果还想彻底闭嘴**（可选，非必须）：「Windows 安全中心 → 应用和浏览器控制 → 基于声誉的保护」，关掉「检查应用和文件」。或者在 `.bat` 上右键 → 属性 → 勾「解除锁定」。也可以修文件类型描述：

```powershell
# 恢复 .bat 的文件类型描述（需要管理员）
Set-ItemProperty -Path "Registry::HKEY_CLASSES_ROOT\batfile" -Name "(default)" -Value "Windows 批处理文件"
```

### 视觉管线（美术资源从哪来）

地图与角色**不是手绘资产，是脚本生成**的。三支脚本都在 `tools/`，改完重跑即可，不用开编辑器：

| 脚本 | 作用 | 关键参数 |
|---|---|---|
| `tools/map_galstyle.py` | 测绘底图 → galgame 柔光背景 | `CROP=(134,116,1350,900)` 裁掉四周坐标标注与空白街景；`LANCZOS` 拉到 2400×1600 → `BILINEAR` 降 1/2 → 逐像素 `classify()` 落低饱和调色板（GREEN/BLUE/CLAY/NEUTRAL 共 14 色）→ **`BICUBIC` 放大（绝不用 NEAREST）** → `GaussianBlur` → 13% 暖光混合 → 径向暗角 |
| `tools/make_player_sprite.py` | 俯视玩家立牌 | 逻辑 32×48，`S=4` 超采样后 `LANCZOS` 缩回；头发用 `d.chord(...,180,360)` 半圆（**不能用整椭圆，会遮住眼睛**）；`MaxFilter(3)` 造外描边 + 高斯脚影 |
| `tools/map_pixelize.py` | 像素风备选底图 | `campus_pixel.png`，已不接入 |

产物：

| 文件 | 尺寸 | 用在哪 |
|---|---|---|
| `assets/images/campus_gal.png` | 2400×1600 | `campus_main` 地图背景（`background_image`） |
| `assets/images/player_top.png` | 42×58 | 玩家 `Sprite2D`，`PLAYER_SPRITE_SCALE=0.87` |
| `assets/images/player.jpg` | 294×180 | 对话立绘兜底（`_portrait_marks` 全指向它） |

> **两条铁律**：
> 1. 新贴图丢进 `assets/images/` 后必须跑一次 `Godot...console.exe --headless --path <proj> --import`，否则 `load()` 静默返回 `null`，画面只剩纯色兜底。
> 2. `project.godot` 的 `textures/canvas_textures/default_texture_filter` 必须是 `1`（Linear）；设成 `0`（Nearest）会把柔光底图切回硬像素台阶。

### 操作

| 场景 | 按键 |
|---|---|
| 移动 | `A/D/W/S` 或方向键 |
| 疾跑（耗体力，连续 30s 施加 tired） | `Shift` |
| 状态书 | `B` |
| 开发面板 | `F9` |
| 地图编辑器 | `F8`（`1`/`2` 切模式） |
| 对话推进 | `空格` / 回车 / 鼠标 |
| 对话选项 | `1`–`9` 或点击 |
| 数值面板 | `C`（需先被 `stats_enable` 解锁；当前 `stats_enable` 仍是 no-op，见 §16.2） |
| 小游戏内 | 方向键/`WASD` 移动、`空格` 跳跃或确认、`1`–`4` 选项、`ESC` 放弃 |

### 启动流程（当前实现）

```
CampusScene._ready()
  → 载入 registry，取第一张地图（campus_main）
  → 若第一个章节 id == "prologue"，延迟入队播放序章
  → 序章结束 next="map:campus_main" → 回校园
  → 走进触发器 → 章节 / 小游戏 / 传送
  → 小游戏：CampusScene.start_minigame(id) → registry 校验 → 挂载 MinigameLayer
           → 逐帧推进 → finished(win, score) → 回写数值 → closed → 清引用
```

> 尚无开场动画与标题页（`图纸.md` 的"主程序"部分未实现），见 §15。

---

## 15. 开发路线图（按优先级）

### P0 · 补完第一章可玩闭环

1. **开场动画 + 标题页**：厂牌/提示渐显渐隐 → logo+背景+BGM → "按任意键继续" → 右侧 新游戏/读档/设置/退出；新游戏进 `chapter:prologue`，有档进地图。
2. **`start_class_selfintroduce` 写实**：现在只有一句占位"（新章节的第一句话。）"。原案素材充足（一班四人登场、自我介绍、星琪颤抖抬头），应扩成 10+ 节点含选项。
3. **`prologue.json` 改用真实设定**：现在的"林学姐/搬行李"是通用模板，与原案（白鸽送信、废墟、保安、黄白黑校门）无关。应重写为原案序章，或降级为"入学前夜"短章。
4. **补角色建档**：`星然`、`穆老师`（老牧师）、`小白`（鸽子）；`星然` 必须进 `characters.json` 才能走好感。
5. ~~**修 `stat: wisdom / charisma`**~~ ✅ 已做：正式纳入 `PLAYER_DEFAULTS`（初值 10）与 `STAT_BOUNDS`（0–9999），`stat_labels` 补「智力 / 魅力」。

### P1 · 系统接完

6. ~~**小游戏落地**~~ ✅ 已做：`scenes/minigame/MinigameLayer.gd` 一个统一壳 + 7 个玩法（catch/dodge/bird/chase/memory/quiz/battle），`CampusScene.start_minigame()` 挂载、结算回写数值、`closed` 清引用；双层自检 `PASS`。**剩余**：失败后回上一地图的「补一次机会」流程、小游戏专属 BGM/音效。
7. **数值面板 UI**：`stats_enable` 目前是 no-op，`C` 键面板需实做（右上角、图标+数值、读 `ui_text.stat_labels`）。
8. **战斗**：`skills.json` 有 `basic_strike` / `red_eye`，`battle` 小游戏有 `enemy_hp 2400`，两者要对接（星颖赤瞳 = 高亮弱点）。
9. **物品/背包**：`items.json` 有数据，缺使用 UI 与 4 格背包（原案设定：两个衣兜+两个裤兜 = 4 格）。
10. **线路模块**：8 个 `RouteXxx` 派生自 `RouteModule.gd`，按 `unlock_affection=60` 解锁；线路切换要联动 `campus_forms`。

### P2 · 内容量产

11. **第一章全流程**：按原案逐段落地 —— 校门志愿者 → 女寝（绅士分支）→ 游/企孙楼（权限不足）→ 食堂（+HP）→ 厕所（黄毛交易，触发后续战斗）→ 实验楼机房（密码）→ 东操（焊棒）→ 广告墙（分班）→ 一班自我介绍 → 宿舍星洲夜谈（CS/apk/社会现状）→ 白鸽啄晕 → 医务室（星颖背人）→ 星脑觉醒 → 数学课刷 IQ → 天台星琪（《星缘》认主/初吻/匕首）→ 教室密谈 → 二班巡礼（星芷/星月/星绝/星镜）→ 星然画晚霞 → 午休情报（无校长）→ 社团时间星芷门（好感 10 解锁）→ 鸽子家族 & 小白。
12. **《星缘》读书系统**：每翻一页解锁一段文本/一张星空图；页码作为 flag；对应 `lore_notes.json` 的解锁。
13. **星脑界面**：8 项数值 + 4 格背包 + 三维角色图 + "刀子图案"（未解）。
14. **题库填充**：`questions.json` 三难度全空 —— quiz 目前用 `MinigameLayer.QUIZ_BANK` 内置 8 题兜底；把题写进 `questions.json` 后应改为优先读外部题库、内置题只当 fallback。

### P3 · 打磨

15. **美术替换**：立绘/CG/BGM 目前大量回退占位（`player.jpg` / `YYDS.png`）。`FileID` 目录约定已在 §10.3，补文件即可，不改代码。
16. **地图美术**：`campus_pixel.png` 是像素化底图，碰撞箱/触发器需按新底图重标（F8 编辑器正是为此做的）。
17. **时段光照**：原版有清晨/白天/黄昏/夜间色调平滑过渡，Godot 版未实现（`campus_forms` 的 tint 只做形态）。
18. **存档多槽**：现单档，原版 10 槽 + `latest.json`。

---

## 16. 缺陷台账（写代码时别踩）

### 16.1 本轮已修（2026-12-12 夜间批）

| 位置 | 原问题 | 修法 |
|---|---|---|
| `data/game/dialogues/librarian.json` | 选项 `"next": "null"` 是**字符串**，选中后找不到节点，表现为「点了没反应」 | 批量归一为 JSON `null`（走 `_finish()` 正常收尾） |
| `data/game/dialogues/greeting.json` | `senpai_2` 的 `"speaker": ""`、`"text": "我叫"` 断句 | 补说话人「志愿者」+ 补完整台词 |
| `data/game/chapters/prologue.json` 等 7 个文件 | `stat: wisdom / charisma` 未定义，`add_stat` 警告后返回 0 | **正式纳入** `PLAYER_DEFAULTS`（初值 10）与 `STAT_BOUNDS`（0–9999），`ui_text.stat_labels` 补「智力 / 魅力」，全项目 stat 动作全部生效 |
| `data/game/maps/main_building_2f.json` | 文件存在但 `registry.json` 未登记，`map:main_building_2f` 进不去 | `maps` 补 `{ "id": "main_building_2f", "file": "maps/main_building_2f.json" }`；F9 面板加直达按钮 |
| `data/game/maps/science_building.json` | `collision_boxes: []`，可穿墙 | 用 `interior.courtyard_walls` 4 段 + 房间外框 4 段生成 8 个碰撞箱 |
| `scenes/ui/DebugPanel.gd` | 7 个小游戏按钮**缩进错位**，跑在函数体外，整个文件编译不过 | 归位到 `_add_button` 序列内 |
| `scenes/minigame/MinigameLayer.gd` | 成员变量 `_input` 与 Godot 虚函数 `_input` 同名，编译报 `Function "_input" has the same name as a previously declared variable` | 全量改名 `_typed` |
| `scenes/minigame/MinigameLayer.gd` | `_canvas` 未就绪时调 `queue_redraw()` 刷屏 `Cannot call method 'queue_redraw' on a null value` | `_draw_all` / `_input` 入口加 `if _canvas == null: return` 守卫 |
| `scenes/minigame/MinigameLayer.gd` | bird 用列表索引判重，删管道后索引漂移 → 重复计分 | 管道带自增 `uid`，按 uid 判重 |
| `scenes/minigame/MinigameLayer.gd` | quiz 答完最后一题后 `_fb_timer` 不推进，卡死无法结算 | 去掉 `_q_index < size-1` 限制，交给 `_next_question()` 越界结算 |
| `scenes/campus/CampusScene.gd` | `start_minigame` / `_on_minigame_finished` / `_on_minigame_closed` 逻辑写在函数体外（与 DebugPanel 同源的手工编辑事故），缩进错位 | 重写这三个函数并接回信号 |
| `data/game/maps/campus_main.json` | `background_image` 指向 `C:/Users/seewo/Desktop/...`，换机即空白 | 改 `res://assets/images/campus_pixel.png` |

### 16.2 仍待修

| 位置 | 问题 | 影响 |
|---|---|---|
| `data/game/maps/campus_main.json` | 触发器 `door_swim-pool` / `星芷` 的 `actions` 为空数组 | 走过去什么都不发生（星芷应是「好感 10 开门」的钩子） |
| `data/game/chapters/start_class_selfintroduce.json` | 只有一句占位文本 | 第一章主线断在此处 |
| `data/characters.json` | 缺 `星然` / `穆老师` / `小白`；`xingjing` 的 name 写成「星境」（原案是**星镜**） | 原案主要角色无法走好感 |
| `data/questions.json` | 三难度题库全空（小游戏暂用 `MinigameLayer.QUIZ_BANK` 内置 8 题兜底） | quiz 内容不可配置 |
| `StoryManager._apply_effects` | `stats_enable` 是 `pass` | 数值面板「解锁」状态无处记录（需加 flag） |
| `StoryManager._apply_ref` | 只认 `map/chapter/minigame/classroom` 四种前缀 | 新引用类型要同步改这里 |
| `scenes/ui/MapEditor.gd` | 触发器 `actions` 目前只能手写 JSON 文本，没有可视化 action 编辑行 | 建完框还要去改文件，编辑器闭环差一步 |
| `scenes/ui/StoryEditor.gd` | 选项的 `next` 只能手填节点 id，没有下拉选择 | 手滑写错 id 就静默走到 `_finish()` |
| `autoload/Storage.gd` | `migrate()` 只在回落时手动调用，没有启动自动迁移 | 从 `user://` 换到 `user_data/` 的老档需要手动搬一次 |

## 17. 加内容的操作手册

### 新增一张地图

1. 复制 `data/game/maps/campus_main.json` → 改 `id` / `layer` / `world_size` / `spawn` / `background_image`
2. 在 `registry.json` 的 `maps` 加 `{ "id": "xxx", "file": "maps/xxx.json" }`
3. 任何触发器的 `actions` 里写 `{ "type": "map", "id": "map:xxx" }` 即可跳转
4. 用 F8 编辑器对着底图标碰撞箱/触发器（差分保存，不动原文件）

### 新增一个章节

1. 写 `data/game/chapters/xxx.json`（`start_node` + `nodes` + `options` + `effects` + `on_enter`）
2. 在 `registry.json` 的 `chapters` 加一行；`next` 写 `"map:xxx"` 可无缝回地图
3. 触发器里 `{ "type": "chapter", "id": "chapter:xxx" }`

### 新增一个事件

1. `data/events.json` 加一条（`scene` / `conditions` / `variants` / `priority` / `once`）
2. `data/dialogues/*.json` 写对应台词体（含 `lines` 与 `on_end`）
3. 条件类型不够就在 `EventManager.CONDITION_HANDLERS` 加一项 + 写 `_cond_xxx()`

### 新增一种动作/效果

- 纯数据副作用（改数值/flag/状态）→ `StoryManager._apply_effects()` 的 `match` 加一支
- 需要场景参与（切图/传送/重建）→ `MapManager.apply_actions()` 转发 + `CampusScene._on_map_action()` 加一支
- 需要新全局规则 → 加进对应 autoload，**不要**写进 DebugPanel

### 新增一项数值

1. `GameState.PLAYER_DEFAULTS` 加键与初值
2. `GameState.STAT_BOUNDS` 加上下界
3. `data/ui_text.json` 的 `stat_labels` 加中文标签
4. 数值面板/状态书自动渲染

> 历史遗留：`wisdom` / `charisma` 来自 PyGame 版 `settings.DEFAULT_STATS`（智力/魅力，初值 10 无上限），Godot 版现已正式纳入总表，不要再当作「未定义属性」。

---

## 18. 与 PyGame 原版的对应关系

| PyGame | Godot 4.7 | 说明 |
|---|---|---|
| `main.py` 主循环 | 引擎主循环 + `CampusScene._physics_process` | 开场/标题页尚未移植 |
| `identifier.py` | `StoryManager._clean_ref` + 约定 | 未独立成模块 |
| `settings.py`（`TILE=32`） | `CampusScene` 常量 + `world_size` | 编辑器栅格仍按 32 对齐 |
| `registry.py` / `content_manager.py` | `StoryManager` / `MapManager` / `GameState.load_all_data` | 拆成三个加载器 |
| `player_stats.py` | `GameState.player` + `STAT_BOUNDS` | 8 项固定 |
| `game_state.py` | `GameState` | 唯一真相源 |
| `save_manager.py` | `SaveManager`（单档） | 原版 10 槽 |
| `action_runner.py` | `StoryManager._apply_effects` + `MapManager.apply_actions` | 动作表见 §11.4 |
| `ui_theme.py` | Godot Control 节点 + `ui_text.json` | 无主题函数库 |
| `map_runtime.py` | `CampusScene` + `MapManager` | 玩家居中相机一致 |
| `scenes/explore_scene.py` | `CampusScene` | — |
| `scenes/dialogue_scene.py` | `StoryManager` + `DialogueBox` | 自动/快进/跳过未实现 |
| `scenes/minigame_scene.py` | **未实现** | 7 个小游戏只有参数 |
| `config_editor.py` | `MapEditor.gd`（F8） | 差分保存，不覆盖原文件 |
| `user/saves/slot_1..10.json` | `user://save.json` | — |

**原版有、Godot 版还没有**：开场动画、标题页、对话的自动/快进/快退/跳过（ESC）、上一个/下一个选项按钮、10 槽存档、小游戏、时段光照、`C` 数值面板、BGM 播放。

---

## 19. 目录保留声明

- `../galgame/`（PyGame 原版：源码、素材、38 个 `__pycache__`）**完整保留，未改动**。
- `../docs/`（迁移过程文档）保留。
- `Xingyuan/.godot3_backup/`（更早的 Godot 3.5.3 版本源码）保留，未删。
- `Xingyuan/.import/` 是导入缓存，`.gitignore` 已排除。
- 本目录**只新增/改造 Godot 版文件**，不删除任何原文件。

---

## 20. 更新记录

- **2026-12-12（编辑器视觉层：模态底板 / 层级重排 / 输入框补样式 / HUD 去重）**：
  - **`StoryEditor` 不透明底板**：`_root` 挂 `StyleBoxFlat`（`bg_color=(0.075,0.075,0.105,0.985)`、圆角 14、蓝边 `(0.62,0.72,0.96,0.35)`、`shadow_size=18`、内容边距 16），外框边距 40 → **24**。改前面板半透明，底下的地图花纹与表格线叠在一起，数字读不清。
  - **新增 `StoryEditor._style_input(c, tall)`**：给 `_f_speaker/_f_portrait/_f_bg/_new_id/_f_text/_f_onenter` 补 `normal` + `focus` 两个 StyleBox（深底 + 聚焦蓝边 `(0.55,0.78,1.0,0.95)`）。改前 Godot 默认边框在深色底上几乎不可见，**整片看起来是黑的**，找不到能输入的位置。
  - **层级重排**：`StoryEditor.layer` 19 → **60**（模态工作区，不能被 `DialogueBox`(50) 压住）；`MapEditor._ui.layer` 18 → **55**（拖框时属性面板要能盖住对话框）。层级顺序固化为 编辑器(60/55) > 对话框(50) > 状态书(40) > 开发面板(20)。
  - **修 HUD 重复刷屏**：F8 编辑中原来同时写 `_hint_label`(24,103) 与 `_editor_hint`(24,178)，两行文案一字不差。现在编辑中 `_hint_label` 留空，指令只由青色 `_editor_hint` 承担；退出编辑时改写为「地图编辑已关闭」。规则：同一块屏幕同一句话只出现一次。
  - **新增 README §13.9「编辑器视觉层与层级约定」**：把层级表、底板参数、`_style_input` 配色表、HUD 去重约定写成可复用的规则，以后加 UI 照着办。
  - **行数同步**：§13.2 `MapEditor.gd` 781 → 770 行；§13.5 `StoryEditor.gd` 643 → 679 行；§13.5 快捷键条的 `layer = 19` → `layer = 60`。
  - **验收**：`--editor-smoke` 输出 `[EDITOR] RESULT: PASS`（rect_ok / convert_ok / select_ok / map_save_ok / story_save_ok / overlay_applied / overlay_dropped 全 true）；三张截图（`shot_campus.png` / `shot_story_editor.png` / `shot_map_editor.png`）逐张核对通过。
- **2026-12-12（截图自检通道 `--shot` / `--shot-editors`）**：
  - **新增 `CampusScene.run_shot()`**：主场景渲染若干帧后 `get_viewport().get_texture().get_image().save_png()` 落到 `tools/shot_campus.png`，用于验证底图/HUD/对话框首帧的实际观感。
  - **新增 `CampusScene.run_editor_shot()` + `_save_shot(file_name)`**：自动开 F7 存一张、关 F7 开 F8 再存一张，一次跑出 `shot_story_editor.png` / `shot_map_editor.png`。CLI 入口 `--shot-editors`。
  - **为什么要它**：`--editor-smoke` 只能断言数据写对了，断言不了「控件在不在、有没有互相压字、提示条文案对不对」。截图是唯一能一眼看出 UI 回归的手段。
  - **踩坑记录**：`-s res://xxx.gd`（`extends SceneTree`）跑编辑器截图行不通 —— ① `-s` 只认项目内脚本，放仓库根 `tools/` 会 `File not found`；② headless 没有渲染目标，`get_viewport().get_texture()` 返回 `null`；③ headless 下 `-s` 脚本抛错不会自动退出，会挂到 300 秒超时并连带重置 pwsh 会话。结论：**截图必须走游戏内 CLI 分支**，让主场景活着渲染。
  - **首轮截图验收结论**：底图为 `campus_restyle.png` 柔光 gal 风、无黑边；HUD 五区无压字；右上角提示已是「WASD 移动 · Shift 疾跑 · B 状态书 · F9 开发面板 · F8 地图编辑 · F7 剧情编辑」；F7 左列 13 项（9 章节 + 4 对话图）、F8 属性面板含 `类型/标签/ID/x/y/w/h/激活/可重复/actions/删除/复制`。
  - `--smoke` / `--editor-smoke` / `--shot` / `--shot-editors` 四条通道均正常。
- **2026-12-12（存储层 Storage：修 `user://` 写入全面失败）**：
  - **新增 `autoload/Storage.gd`（161 行）**：`user://` 不可写时（本机 `ERR_CANT_OPEN(12)`）自动回落到项目内 `user_data/`，判定方式是「写探针文件再删」。API：`path/ensure_dir/write_text/read_text/exists/remove/list_files/display/migrate`。作为 `project.godot` 的第一个 autoload。
  - **改造 6 个调用点**：`SaveManager`（整文件重写）、`StoryManager`（覆盖层扫描 + `drop_overlay` + 新增 `get_overlay_path`）、`MapEditor`（`_edit_path`/`load_edits`/`save_edits`/`export_full_map`）、`StoryEditor`（`_save_payload`）、`CampusScene`（保存提示文案）。**全项目 `user://` 直接引用清零。**
  - **`project.godot` 补注册 `input`**：`map_editor_toggle`(F8)、`story_editor_toggle`(F7) 原来只靠 `_unhandled_input` 里的裸 `KEY_F7/F8` 判断，现在正式进 input map；`GameState.INPUT_ACTIONS` 同步补 `story_editor_toggle`。
  - **HUD 提示补 F7**：右上角与 `_controls_label` 现在显示「F9 面板 · F8 地图 · F7 剧情」。
  - **`.gitignore` 补** `Xingyuan/user_data/`、`.tmp_appdata/`。
  - **删掉 `$env:APPDATA` 外部 hack**：`--smoke` / `--editor-smoke` 现在在真实环境（不改任何环境变量）下直接双 `PASS`。
  - **踩坑记录**：① PowerShell here-string 会把 tab 吞成空，写 GDScript 必须用「占位符 → `.replace("~", "\t")`」的写法，否则 `Parse Error: Expected indented block after function declaration`；② `$env:APPDATA` 一旦设过会**跨命令持久**，造成验证假通过，改完必须显式复位；③ 改常量（`user://x` → 相对路径）要同步 grep 所有使用它的 IO 调用点，漏一处就静默写错目录。
  - `--smoke` / `--editor-smoke` 双 `PASS`。
- **2026-12-12（可视化编辑器：拖拽建框 + 剧情节点编辑）**：
  - **新增 `scenes/ui/StoryEditor.gd`（643 行）**：F7 打开剧情节点编辑器。左侧列章节/对话图（读 `StoryManager.registry`），中间列节点，右侧编辑 `speaker / portrait / background / text / next / on_enter / options[]`；支持新建图、加删节点、设为起始、增删选项行、effects 文本直写、试玩、保存、写回。
  - **覆盖层机制**：`StoryManager` 加 `EDIT_DIR = "user://story_edits"`、`overlays` 字典、`_apply_story_overlays()`（`load_game_data()` 末尾自动调用）、`has_overlay()` / `get_overlay_count()` / `drop_overlay()`。保存写 `user://story_edits/<graph_id>.json`，**不动 `res://`**，热重载后立即生效。
  - **MapEditor 升级**：`1/2` 切画笔类型 → 左键拖拽即按当前类型建矩形；点选已有框可**整体拖动平移**；`T` 一键把选中矩形在触发器/碰撞箱间改判（先移除再以新类型重建，不会两边都挂）；`E` 属性面板可改 label/active/repeat/actions/精确 x-y-w-h；`D` 复制；`Del` 删除；`Esc` 取消选中。
  - **修计数翻倍 bug**：`current_triggers()` / `current_boxes()` 原来直接遍历 `MapManager` 的活数据，而 `apply_to_map()` 又写回同一份，导致每建一个框 +2（11→13）。改为 `bind_map()` 时对运行时地图拍 `_base_triggers` / `_base_boxes` 快照，遍历快照后恢复（11→12）。
  - **新增程序化 API**：`create_rect()` / `convert_selected_to()` / `select_trigger()` / `select_box()` / `resize_selected()` / `get_selection()`，都是给自检和外部工具调用的稳定入口。
  - **HUD 反馈**：`CampusScene` 接 `MapEditor.selection_changed` 信号，左上角金色小字实时显示「已选：触发器 xxx · T 改判类型」；编辑器顶部提示条补全全部按键。
  - **新增 `--editor-smoke` 自检**：地图段（建矩形→改判→选中→存盘→重载）+ 剧情段（写覆盖层→重载→断言生效→丢弃→断言移除），PASS 输出见 §13.6。
  - **踩坑记录**：Godot 4 的 GDScript **不支持多行字典字面量**（`var d := {"a": {...}, "b": {...}}` 跨行会 parse error），必须拆成分步赋值；`:=` 推断不出动态调用返回值类型，需显式标注；无头自检必须先 `$env:APPDATA = "<项目>/.tmp_appdata"`，否则 `user://` 写入 `ERR_CANT_OPEN(12)`。
  - `--smoke` 与 `--editor-smoke` 双 PASS。
- **2026-12-12（相机自反馈 + 底图下缘）**：
  - **修「角色走到画面外」**：`CampusScene._keep_player_in_view()` 原来写 `_player.global_position - view * 0.5`。`_player` 是 `_world` 的子节点，`global_position = position + _world.position = position - _cam_pos`，于是相机偏移被算了两次，`_cam_pos` 每帧继续外推、撞到 `clampf` 边界后停住，玩家继续沿负方向走就离开可视区。改为 `_player.position` 后自反馈消失。
  - **同批坐标系修正**：`MapManager.check_triggers(_player.position)`（触发器 rect 存的是地图坐标系）、`_player.position = MapManager.get_spawn()`、`spawn` / `spawn_at` 两个动作的赋值，共 5 处 `global_position` → `position`。
  - **铁律**：「手写 `_world.position = -_cam_pos` 伪相机」下，相机、触发器、出生点、剧情 spawn 全部必须用**兄弟节点坐标系（局部 `position`）**，混用 `global_position` 一定自反馈。
  - **底图下缘**：源图最底部 84px 是「493.91 / 494.5 / 492.3」测绘坐标标注带，`CROP=(134,116,1350,900)` 保不住整条，玩家走到南边界就看见数字与空白。`tools/map_galstyle.py` 增加 `BAND=84` 收尾处理：取上方 8px 条纹纵向拉伸 + 高斯 9 模糊盖住数字，再对 ±14px 接缝二次柔化，不留硬边、不动碰撞与建筑相对位置。
  - **小游戏 id 截断**：`_on_map_action` 的 `minigame:` 分支写成 `ref.substr(10)`，而 `"minigame:"` 只有 9 字符，导致 HUD 显示「小游戏：attle」。改为 `substr(9)`。
  - `--smoke` 复跑 `PASS`。
- **2026-12-12（gal 视觉化 + 启动器）**：
  - **底图**：`tools/map_galstyle.py` 重写，加 `CROP` 裁掉测绘坐标数字，改「BICUBIC 放大 + 高斯 + 暖光 + 暗角」的柔光链，产出 `campus_gal.png`（2400×1600）。`project.godot` 全项目纹理过滤改 Linear。
  - **玩家**：`tools/make_player_sprite.py` 新建，输出 42×58 描边立牌 `player_top.png`，替换原来的 `player.jpg` + 26×46 色块双绘制；碰撞体仍 26×46，位置下移 3px 对齐脚底。
  - **HUD**：底板 `ColorRect` → 圆角 `Panel` + `StyleBoxFlat`（圆角 10、描边 26% 紫、8px 投影）；新增第 5 行「对话：章节 · 节点」，金色 15px，节点在跑时实时刷新。
  - **对话框**：`DialogueBox.gd` 整体重写为 galgame 风格 —— 圆角 16 半透明底板 + 26px 姓名条 + 22px 正文（带投影）+ 圆角选项按钮（hover 高亮）+ 立绘改 `TextureRect` 自适应 430px 高。
  - **相机首帧**：修 `_on_map_loaded()` 未初始化 `_world.position` 导致开局视野落在底图左上角外的问题（补 `_keep_player_in_view()` 与 `if not _cam_init` 分支内的立即对齐）。
  - **占位装饰**：有真实底图时不再绘制 `get_decorations()` 的色块；`circle` 分支改 `Polygon2D` 28 边形近圆。
  - **启动器**：新增 `启动星缘.exe`（`tools/launcher_win/Launcher.cs` 经 `csc` 编译，65 KB），`.lnk` 全部改指它。解决「目前无法访问 SmartScreen / 文件类型 @@FileType@@」反复弹窗。
  - `--smoke` 复跑 PASS。

- **2026-12-11**：Godot 4.7 工程骨架、8 个 autoload、数据驱动校园主场景、序章/章节/触发器链路、事件台词链路、F9 开发面板、README 初版。
- **2026-12-11（运行验证）**：内置 Godot 4.7.2-stable；修 GDScript 编译错误（Variant 推断、缩进、RouteModule 残留、DebugPanel API）；修章节路径重复拼接；接校园俯视背景；面板默认隐藏 + F9 映射；加启动 bat。
- **2026-12-11（收尾）**：修 `--smoke` 文档错字（`run_smoke_test()` 首字母被换行吞掉）；`galgame/` 的 `__pycache__` 移出版本控制（物理保留）。
- **2026-12-12**：存档/读档按钮接 F9 面板；角色立绘（缺失回退 `player.jpg`）；玩家 Sprite2D + 平滑相机；像素风 `campus_pixel.png` + `tools/map_pixelize.py`；F8 地图编辑器（触发器/碰撞箱差分编辑）；`--smoke` PASS。
- **2026-12-12（启动与 HUD 修复）**：修 `启动星缘.bat` 中文乱码（原内容被存成 UTF-8 但 cmd 代码页 936，标题显示成 `鏄熺紭`）+ SmartScreen 拦截——改为纯 ASCII 内容、GBK 编码、`Start-Process` 拉起 exe；新增 `启动星缘.lnk`（项目根）与桌面 `星缘.lnk`，双击不弹 SmartScreen。HUD 重做：左上信息区加半透明底板 + 字体描边（原来直接压在亮色地图上看不清）；`地图` 行取错值的 bug 修复（`_on_map_loaded` 里用了尚未赋值的 `current_map_id`，显示为空）；操作提示移到右上角小字，不再被底部对话框遮挡；删掉重复的 hint 文案。
- **2026-12-12（小游戏接入 + 数据修复批）**：
  - **7 个小游戏全部接通**：新增 `scenes/minigame/MinigameLayer.gd`（1100+ 行），把 PyGame 版 `minigame_scene.py` 的 catch（星光接物）/ dodge（星尘躲避）/ bird（飞鸟挑战 Flappy）/ chase（追逐）/ memory（数字记忆）/ quiz（星缘问答）/ battle（深渊魔像弹幕战）1:1 移植；`CampusScene.start_minigame()` 走 `registry.json` 校验后挂载，结算回写数值（quiz/memory → IQ 学术 +0.2，battle/chase → 声誉 +2，bird → 星之力 +3，其余 → 星之力 +1，通过后再加星琪好感 +1）。
  - **双层自检**：`tools/minigame_smoke.gd`（玩法层，带作弊钩子跑满 7 条结算路径）+ `tools/integration_smoke.gd`（接入层，验证挂载/结算/关闭/清空）。两者均 `PASS`。
  - **启动器**：`tools/launcher_win/Launcher.cs` 重编 `启动星缘.exe`（66048 B，`--debug` 切 console 引擎、`--smoke` 直通自检）。解决「目前无法访问 SmartScreen / 文件类型 @@FileType@@」弹窗：`启动星缘.bat` 等四个文件复查均无 Zone.Identifier，拦的是 `.bat` 的文件类型关联，`.exe` 直启不受影响。
  - **数据修复 12 项**：见 §16.1 台账（librarian `"null"`、greeting 断句、wisdom/charisma 正式建档、注册 `main_building_2f`、`science_building` 补 8 个碰撞箱、DebugPanel/CampusScene 缩进错位、MinigameLayer 四处运行时缺陷）。
  - `--smoke` / `minigame_smoke` / `integration_smoke` 三者复跑全 `PASS`。
- **2026-12-12（本次）**：按 `《星缘》故事线原案设计.md` + PyGame 版 README 重写本文件为**完整开发文档**——补世界观/剧情线/角色表/谜面约束、数值与 IQ 双轨、双时钟与时段结算、状态/事件/线路/形态系统、三大标识符、全量数据协议与动作表、代码结构与信号图、存档格式、前端工具、**P0–P3 开发路线图**、10 项已知缺陷、加内容手册、PyGame 对照表；修 `campus_main.json` 的 `background_image` 外机绝对路径 → `res://assets/images/campus_pixel.png`。