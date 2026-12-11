@echo off
chcp 65001 >nul
title 星缘 · 调试控制台
cd /d "C:\Files\XingyuanProject\Xingyuan"
"C:\Files\XingyuanProject\tools\Godot4.7.2\Godot_v4.7.2-stable_win64_console.exe" --path "C:\Files\XingyuanProject\Xingyuan" %*
pause