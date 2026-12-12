@echo off
set "EXE=C:\Files\XingyuanProject\tools\Godot4.7.2\Godot_v4.7.2-stable_win64_console.exe"
set "PROJ=C:\Files\XingyuanProject\Xingyuan"
if not exist "%EXE%" (
  echo [Xingyuan] engine not found: %EXE%
  pause
  exit /b 1
)
"%EXE%" --path "%PROJ%" %*
pause
