@echo off
chcp 65001 >nul
title 星缘 · Xingyuan
cd /d "C:\Files\XingyuanProject\Xingyuan"
if not exist "C:\Files\XingyuanProject\tools\Godot4.7.2\Godot_v4.7.2-stable_win64.exe" (
  echo [星缘] 找不到引擎：C:\Files\XingyuanProject\tools\Godot4.7.2\Godot_v4.7.2-stable_win64.exe
  pause
  exit /b 1
)
echo [星缘] 启动 Godot 4.7.2，游戏窗口即将出现...
start "" "C:\Files\XingyuanProject\tools\Godot4.7.2\Godot_v4.7.2-stable_win64.exe" --path "C:\Files\XingyuanProject\Xingyuan"