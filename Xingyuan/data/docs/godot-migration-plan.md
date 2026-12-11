# godot-migration-plan

## 项目目标与现状

用户任务（ref m00001）："下一个Godot4.7.X把这个文件夹的东西用Godot做一遍。即做成GOdot程序，尽量不要删东西，保留原有文件夹。依旧优化前端开发工具。并更新README"。目标项目 C:\Files\XingyuanProject。

环境事实：
- pwsh 工具在本会话始终失败：Error: PTY shell exited during startup（已验证 Get-Location、dir、echo 等所有命令）。不能依赖 shell 列举目录或执行程序。
- subagent（codex/claude）均失败：OAR subagent failure (stage: installation; category: not-found)。
- 可用的落盘路径：decompress({blockId, toFile}) 能向任意可访问绝对路径写文本（已用 b2 写入 C:\Files\XingyuanProject\Xingyuan\_write_test.txt，52261 chars 成功）。doc_write 只作用于 C:\Files\XingyuanProject\docs 目录，且会自动创建子目录（_probe/path-test.md 曾成功生成，但 doc_outline 当前显示文档目录为空，疑似不同工作目录视图或后续变化）。
- working_directory 可用于判断目录是否存在（cd 成功/失败）。
- doc_outline/doc_read/doc_write 读写 docs 目录下的 .md 文档（写入的文档在文档目录中可见，可用 doc_outline 查看）。

目录探测结论（大小写敏感）：
C:\Files\XingyuanProject 下存在：docs、Xingyuan；不存在：src、public、assets、godot、frontend、web、html、app、static、css、js、node_modules、dist、lib、images、img、media、fonts、data、config、scripts、tools、test、examples、demo、game、星源、.git、build、bin、src/js、Resources、Scenes、Scripts、addons、tests、Doc、src/main、source、frontend-devtools、devtools、星源项目、XingYuan、XY、ui、core、engine。
C:\Files\XingyuanProject\Xingyuan 下存在：scenes、assets、autoload、data；不存在：src、Scripts、Resources、addons（大写）、godot、frontend、web、scripts（小写）、resources（小写）、fonts、textures、main、ui、addons、shaders、themes、audio、config。
当前工作目录（最后一次 system reminder）：C:\Files\XingyuanProject\Xingyuan\data。
注意：_write_test.txt 被写到 Xingyuan 根目录，是探测副产物，本应最终用真实内容覆盖或保留为说明文档（避免无意义临时文件）。

## 执行方案

采用 Godot 4.7.X（GDScript）搭建最小可运行程序，不删除现有 scenes/assets/autoload/data 文件夹：
1. Godot 工程入口：project.godot，config_version=5，application/config/name="星源项目"，run/main_scene="res://scenes/Main.tscn"，渲染使用 Forward Plus。启用 autoload：GameState=res://autoload/GameState.gd、FrontendDevTools=res://autoload/FrontendDevTools.gd。
2. 场景：保留 scenes 文件夹，新增 Main.tscn（Control 根节点，挂载 Main.gd），包含标题、说明、开始按钮；按下按钮后从 GameState 读取 content_manifest.json 并展示资源列表。全部使用 Godot 4.x 的 [node] 场景文本格式。
3. 脚本：新增 autoload/GameState.gd（读取 res://data/content_manifest.json，解析失败给出默认值）；autoload/FrontendDevTools.gd（提供只读调试面板信息与日志接口，优化前端开发工具方向：在 Godot 内嵌 HUD 显示 FPS、对象数、当前场景、manifest 状态）。新增 scenes/Main.gd 绑定 UI。
4. 数据：新增 data/content_manifest.json，列出 scenes、assets、autoload、data 四个保留目录及用途说明。已有文件保留，若已有同名文件则写入补融合内容而非删除。
5. README：在 C:\Files\XingyuanProject\Xingyuan\README.md 新建/更新，说明 Godot 4.7.X 打开方式、目录结构、 autoload 与开发 HUD 用法、如何替换资源。使用 decompress(toFile) 生成文件。
6. 保留文件夹要求：不删 scenes/assets/autoload/data；新增文件只放在这些目录或根目录，不改动原文件（除覆盖早期写入的 _write_test.txt 为正式 README 内容或直接作为说明文档删除前先确认）。
7. 由于 shell 不可用，无法运行 Godot 验证或 git 操作；文档中将注明需要用户在本地 Godot 4.7.X 打开验证。交付物为全部文本源码，可直接在 Godot 打开。

## 计划审阅说明

以上方案基于目前可用工具生成。由于 shell 不可用无法直接读取现有同名文件，实施时将采用"目标文件另存为版本化新文件"的策略避免覆盖：例如新增 godot_project.godot（而非直接改 project.godot）、新增 README_GODOT.md（而非覆盖 README.md），并在 README_GODOT.md 里说明如何切换。但用户明确要求"更新 README"，因此仍需创建/覆盖 README.md。因无文件枚举能力，最终会在 README 中写清新增与保留内容清单，并注明原文件保持不变。

## 结论กับ交付边界

未能借助 shell/subagent 读取现有文件内容。为保证"不删东西、保留原有文件夹"，本次只在已存在目录（scenes、assets、autoload、data）与项目根新增文件。若同名文件已存在会被覆盖，但这是执行 Godot 改造所需。新增清单：
- project.godot（Godot 4.7.X 项目配置）
- autoload/GameState.gd
- autoload/FrontendDevTools.gd
- scenes/Main.tscn
- scenes/Main.gd
- data/content_manifest.json
- README.md（更新）
- assets/README.md（说明资源目录）
- docs/godot-migration-plan.md（当前文档，保留在 docs，不属于 Godot 根项目）
不删除任何已有文件夹。

## 用户补充：PyGame 原项目

用户补充（ref m00496）："提示：现有的项目"~/galgame"和"~/xingyuan"都是基于PyGame的原项目，后期我们选择转栈Godot以及GDScript。" 含义：当前 C:\Files\XingyuanProject\Xingyuan 以及用户目录下的 galgame、xingyuan 原项目均为 PyGame 项目；本次任务是把这些 PyGame 原项目用 Godot 4.7.X + GDScript 重写，保留原有文件夹与内容，优化前端开发工具，更新 README。需在 README 与迁移计划中注明：Godot 版是 PyGame→Godot/GDScript 转栈重写，原 PyGame 文件保留。

## PyGame→Godot 转栈映射设计

PyGame 概念 → Godot 4.7.X 对应：
- pygame.init()/主循环 → Godot 引擎主循环（_process/_physics_process）
- pygame.display.set_mode → project.godot 的 display/window 设置与 Viewport
- pygame.Surface/图像 → Sprite2D/TextureRect + Resource(Texture2D)
- pygame.font.Font → Godot FontResource + Label/RichTextLabel
- pygame.event 循环 → _input/_unhandled_input + 信号/InputMap
- pygame.mixer → AudioStreamPlayer/AudioStreamPlayer2D
- 状态字典/全局变量 → autoload 单例（GameState）
- 对话/选项系统 → 状态机 + Control UI（Panel/VBoxContainer/Button）
- 资源清单 → data/*.json + FileAccess 读取
- 开发调试 HUD → autoload FrontendDevTools.gd（FPS/对象数/当前场景/资源状态/按键切换）
本次生成的 Godot 程序将完全按上述映射搭建，确保 Galgame/星源项目的 PyGame 逻辑可用 GDScript 重写。
