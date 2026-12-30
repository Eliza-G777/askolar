@echo off
rem Double-click to run Supademy on this computer without an editor. Close the window to stop it.
title Supademy
cd /d "%~dp0"
set "PY=python"
where py >nul 2>nul && set "PY=py -3"
%PY% --version >nul 2>nul
if errorlevel 1 (
  echo Python 3 is needed: https://www.python.org/downloads/
  pause
  exit /b 1
)
%PY% tools\preview.py %*
echo.
pause
