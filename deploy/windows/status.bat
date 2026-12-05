@echo off
setlocal EnableExtensions EnableDelayedExpansion
chcp 936 >nul
set "ROOT=%~dp0..\..\"
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
title 菜品盲盒点餐系统 - 状态体检
set "SCRIPT=%ROOT%scripts\status.ps1"
set "ROOT=%ROOT:~0,-1%"
if not exist "%PS%" (
  echo [错误] 未找到 Windows PowerShell：%PS%
  pause & exit /b 1
)
if not exist "%SCRIPT%" (
  echo [错误] 未找到体检脚本：%SCRIPT%
  echo [建议] 确认 status.bat 与 scripts\status.ps1 一起在根目录里。
  pause & exit /b 1
)
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%" -Root "%ROOT%" %*
set "RC=%ERRORLEVEL%"
echo.
if "%RC%"=="0" echo 体检结论：没有失败项（警告仍会列在上面）。
if "%RC%"=="1" echo 体检结论：存在失败项，请按每条「处理」里的命令修完再跑一次 status.bat。
echo.
echo 按任意键关闭本窗口（体检是只读的，不会改动任何文件或服务）。
pause >nul
exit /b %RC%
