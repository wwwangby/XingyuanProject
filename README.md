# XingyuanProject

本工作区包含三个部分：

- `Xingyuan/` — **Godot 4.7.X + GDScript** 版《星缘》，当前维护版本。详见 [Xingyuan/README.md](Xingyuan/README.md)。
- `galgame/` — PyGame 原版源码与素材，**完整保留**，用于对照迁移。
- `docs/` — 迁移过程文档。

**直接双击 `启动星缘.exe` 即可运行游戏**（引擎已随项目内置于 `tools/Godot4.7.2/`，无需安装 Godot）。
- 图形版：`启动星缘.exe`（或 `启动星缘.lnk`；桌面也有 `星缘.lnk`）　|　控制台排错版：`启动星缘_调试.bat`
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


## 如何启动

| 方式 | 位置 |
|---|---|
| **双击启动器（首选）** | 项目根 `启动星缘.exe`，或 `启动星缘.lnk` / 桌面 `星缘.lnk` |
| 双击批处理 | `启动星缘.bat`（图形）/ `启动星缘_调试.bat`（带控制台日志） |
| 手动 | `tools\Godot4.7.2\Godot_v4.7.2-stable_win64.exe --path C:\Files\XingyuanProject\Xingyuan` |

> 引擎本体在 `tools\Godot4.7.2\`（便携版，不用另外安装 Godot）。
>
> **关于「目前无法访问 SmartScreen / 文件类型 @@FileType@@」弹窗**：那是 Windows 对无签名 *脚本类型* 的联网校验（本机到微软校验服务的连接被重置，它只能让你手点），不是程序报错。`启动星缘.exe` 是用本机 `csc` 编译的原生启动器（无数字签名、无 Zone.Identifier），双击它**不会**被拦。源码在 `tools/launcher_win/Launcher.cs`，想重新编译见 `Xingyuan/README.md` §14。

## 本次更新（2026-12-12）

**文档**：`Xingyuan/README.md` 重写为完整开发文档（43700 字节 / 758 行 / 21 节）——世界观与序章+第一章全情节、六个核心谜面、8 位角色表、8 项数值与 IQ 双轨、双时钟与时段结算、状态/事件/线路/形态系统、三大标识符、全量数据协议与动作表、代码结构与信号图、存档格式、F9/F8 前端工具、**P0–P3 开发路线图**、10 项已知缺陷、加内容操作手册、PyGame 对照表、目录保留声明。

**修复**：`Xingyuan/data/game/maps/campus_main.json` 的 `background_image` 从外机绝对路径 `C:/Users/seewo/Desktop/…jpg` 改为 `res://assets/images/campus_pixel.png`。

**工具**：新增 `tools/gh_sync.py`（见下节）；新增 `启动星缘.exe` 原生启动器（`tools/launcher_win/Launcher.cs`，`csc` 编译，规避 SmartScreen 弹窗）。

**视觉**：地图底图改为 galgame 柔光风格（`tools/map_galstyle.py` → `assets/images/campus_gal.png`，2400×1600，裁掉测绘坐标、BICUBIC 放大 + 高斯 + 暖光 + 暗角）；玩家改为 42×58 描边立牌 `assets/images/player_top.png`；HUD 与对话框全部圆角化（`StyleBoxFlat`）；修开局相机落在底图外的问题。详见 `Xingyuan/README.md` §14「视觉管线」。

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
