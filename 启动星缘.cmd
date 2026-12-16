@echo off
setlocal
set "ROOT=%~dp0"
set "ENGINE=%ROOT%tools\Godot4.7.2\Godot_v4.7.2-stable_win64.exe"
if /I "%~1"=="--debug" set "ENGINE=%ROOT%tools\Godot4.7.2\Godot_v4.7.2-stable_win64_console.exe"
"%ENGINE%" --path "%ROOT%Xingyuan"
endlocal
