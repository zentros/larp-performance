@echo off
rem Starts run-low-end.ps1 without changing the system's script policy.
rem   run-low-end.cmd -LarpExe <larp.exe> -GameExe <game exe> -StateDirectory <folder> [-CardTimes] [-Upscaler fsr]
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run-low-end.ps1" %*
pause
