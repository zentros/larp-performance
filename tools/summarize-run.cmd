@echo off
rem Starts summarize-run.ps1 without changing the system's script policy.
rem   summarize-run.cmd -Log <play.log.err> [-TargetFps 30] [-SkipSeconds 30]
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0summarize-run.ps1" %*
pause
