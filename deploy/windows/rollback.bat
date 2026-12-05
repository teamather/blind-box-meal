@echo off
setlocal EnableExtensions EnableDelayedExpansion
chcp 936 >nul
set "ROOT=%~dp0..\..\"
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
title 菜品盲盒点餐系统 - 数据库回滚
set "SCRIPT=%ROOT%scripts\rollback.ps1"
set "ROOT=%ROOT:~0,-1%"
if not exist "%PS%" (
  echo [错误] 未找到 Windows PowerShell：%PS%
  pause & exit /b 1
)
if not exist "%SCRIPT%" (
  echo [错误] 未找到回滚脚本：%SCRIPT%
  pause & exit /b 1
)

set "PSARGS="
set "EXTRA="
:parse
if "%~1"=="" goto run
set "A=%~1"
if /I "!A!"=="/?" goto usage
if /I "!A!"=="/list" set "PSARGS=!PSARGS! -List"
if /I "!A!"=="/dry-run" set "PSARGS=!PSARGS! -DryRun"
if not "!A:~0,1!"=="/" set "PSARGS=!PSARGS! -From "!A!""
shift
goto parse

:run
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%" -Root "%ROOT%"!PSARGS!
set "RC=%ERRORLEVEL%"
echo.
if "%RC%"=="0" echo 回滚流程结束。
if not "%RC%"=="0" echo 回滚未成功（退出码 %RC%），上面已给出可手动执行的命令。
echo.
echo 按任意键关闭本窗口。
pause >nul
exit /b %RC%

:usage
echo 用法：rollback.bat [参数...]
echo   /list              列出可用备份（最新在前）与对应的回滚命令
echo   /dry-run           只打印计划与校验结果，不导入任何数据
echo   "备份文件路径"      指定用哪份备份；不填则取最新一份
echo.
echo 示例：
echo   rollback.bat /list
echo   rollback.bat /dry-run "D:\newpoject_backups\db\manual-20261104-112306-blind_box_meal.sql"
echo   rollback.bat        用最新一份直接回滚（会先备份当前库，再要求输入 yes 确认）
exit /b 0
