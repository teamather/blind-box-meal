@echo off
setlocal EnableExtensions EnableDelayedExpansion
chcp 936 >nul
set "ROOT=%~dp0..\..\"
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
title 菜品盲盒点餐系统 - 打离线部署包
set "SCRIPT=%ROOT%scripts\build_package.ps1"
set "ROOT=%ROOT:~0,-1%"
if not exist "%PS%" (
  echo [错误] 未找到 Windows PowerShell：%PS%
  pause & exit /b 1
)
if not exist "%SCRIPT%" (
  echo [错误] 未找到打包脚本：%SCRIPT%
  pause & exit /b 1
)

set "PSARGS="
:parse
if "%~1"=="" goto run
set "A=%~1"
if /I "!A!"=="/?" goto usage
if /I "!A!"=="/skip-build" set "PSARGS=!PSARGS! -SkipBuild"
if /I "!A!"=="/dry-run" set "PSARGS=!PSARGS! -DryRun"
if /I "!A!"=="/keep-stage" set "PSARGS=!PSARGS! -KeepStage"
if /I "!A!"=="/skip-build" goto next
if /I "!A!"=="/dry-run" goto next
if /I "!A!"=="/keep-stage" goto next
echo [错误] 无法识别的参数：!A!
goto usage
:next
shift
goto parse

:run
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%" -Root "%ROOT%"!PSARGS!
set "RC=%ERRORLEVEL%"
echo.
if "%RC%"=="0" echo 打包完成，包路径与校验值见上面 [成功] 行。
if not "%RC%"=="0" echo 打包未成功（退出码 %RC%），按上面的中文建议处理后重试。
echo.
echo 按任意键关闭本窗口。
pause >nul
exit /b %RC%

:usage
echo 用法：build_package.bat [参数...]
echo   /skip-build     复用现成的 web\dist 与 jar，不重新构建（快）
echo   /dry-run        只检查前置条件并打印打包计划，不写任何文件
echo   /keep-stage     保留 staging 目录，便于核对包内容（默认打包后删除）
echo   /help          显示本帮助
echo.
echo 产物：D:\newpoject_package\blind-box-meal-版本.zip 与同名目录、SHA256SUMS.txt
exit /b 1
