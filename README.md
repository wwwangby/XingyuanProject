# XingyuanProject

本工作区包含三个部分：

- `Xingyuan/` — **Godot 4.7.X + GDScript** 版《星缘》，当前维护版本。详见 [Xingyuan/README.md](Xingyuan/README.md)。
- `galgame/` — PyGame 原版源码与素材，**完整保留**，用于对照迁移。
- `docs/` — 迁移过程文档。

**直接双击 启动星缘.bat 即可运行游戏**（引擎已随项目内置于 \tools/Godot4.7.2/，无需安装 Godot）。
- 图形版：启动星缘.bat　|　控制台排错版：启动星缘_调试.bat
- 手动：\tools/Godot4.7.2/Godot_v4.7.2-stable_win64.exe --path Xingyuan 或用该引擎打开 Xingyuan/project.godot 后按 F5。
- 操作：方向键移动、Shift 疾跑、B 状态书、**F9 开发工具面板**（默认隐藏，按 F9 呼出）、**F8 地图编辑器**、空格推进对话。F9 面板含存档/读档、像素地图重建与地图编辑保存/导出。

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


## 本次更新（2026-12-12）

新增 F8 地图编辑器（触发器/碰撞箱前端编辑）、存档/读档按钮、角色对话立绘（带回退）、玩家精灵、平滑相机（消除抖动）、橙红/蓝/黑白像素风地图 campus_pixel.png 与转换脚本 tools/map_pixelize.py。--smoke 自检 PASS。详见 Xingyuan/README.md 第 9 节。
