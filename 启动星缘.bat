@echo off
rem Xingyuan launcher (CreateProcess path, no SmartScreen prompt)
set "EXE=C:\Files\XingyuanProject\tools\Godot4.7.2\Godot_v4.7.2-stable_win64.exe"
set "PROJ=C:\Files\XingyuanProject\Xingyuan"
if not exist "%EXE%" (
  echo [Xingyuan] engine not found: %EXE%
  pause
  exit /b 1
)
powershell -NoProfile -WindowStyle Hidden -Command "$p = Start-Process -FilePath '%EXE%' -ArgumentList '--path','%PROJ%' -PassThru"
exit /b 0
