@echo off
setlocal EnableExtensions EnableDelayedExpansion
chcp 936 >nul
set "ROOT=%~dp0..\..\"
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
title 菜品盲盒点餐系统 - Windows 11 一键部署

echo ============================================
echo   菜品盲盒点餐系统 - 一键部署
echo ============================================
echo.

set "PSARGS="
set "UNKNOWN="

:parse_args
if "%~1"=="" goto args_done
set "A=%~1"
set "HIT=0"
if /I "!A!"=="/?" goto show_usage
if /I "!A!"=="/help" goto show_usage
if /I "!A!"=="-h" goto show_usage
if /I "!A!"=="/nobrowser" set "PSARGS=!PSARGS! -NoBrowser"
if /I "!A!"=="/nobrowser" set "HIT=1"
if /I "!A!"=="/dev" set "PSARGS=!PSARGS! -Dev"
if /I "!A!"=="/dev" set "HIT=1"
if /I "!A!"=="/reset" set "PSARGS=!PSARGS! -Reset"
if /I "!A!"=="/reset" set "HIT=1"
if /I "!A!"=="/backup" set "PSARGS=!PSARGS! -Backup"
if /I "!A!"=="/backup" set "HIT=1"
if /I "!A!"=="/dist" set "PSARGS=!PSARGS! -Dist"
if /I "!A!"=="/dist" set "HIT=1"
if /I "!A!"=="/fetch-images" set "PSARGS=!PSARGS! -FetchImages"
if /I "!A!"=="/fetch-images" set "HIT=1"
if /I "!A!"=="/skip-import" set "PSARGS=!PSARGS! -SkipImport"
if /I "!A!"=="/skip-import" set "HIT=1"
if /I "!A!"=="/dry-run" set "PSARGS=!PSARGS! -DryRun"
if /I "!A!"=="/dry-run" set "HIT=1"
if "!HIT!"=="0" set "UNKNOWN=!A!"
if "!HIT!"=="0" goto usage
shift
goto parse_args

:args_done
set "ROOT=%ROOT:~0,-1%"
set "SCRIPT=%ROOT%\scripts\deploy.ps1"
if not exist "!PS!" goto no_powershell
if not exist "!SCRIPT!" goto no_script

"!PS!" -NoProfile -ExecutionPolicy Bypass -File "!SCRIPT!" -Root "!ROOT!"!PSARGS!
set "RC=%ERRORLEVEL%"
echo.
call :describe %RC%
if "%RC%"=="0" goto finish
echo 部署未成功完成，请按上面的中文建议处理后重试。

:finish
echo.
echo 按任意键关闭本窗口（服务窗口不会因此停止）。
pause >nul
exit /b %RC%

:usage
echo [错误] 无法识别的参数：%UNKNOWN%
echo.

:show_usage
echo 用法：deploy.bat [参数...]
echo   /nobrowser       部署完成后不自动打开浏览器
echo   /dev             前端使用 Vite 开发服务器（自带 /api 代理，功能最完整）
echo   /reset           删除并重建数据库 blind_box_meal（先自动 mysqldump 备份，再输入 yes 二次确认）
echo   /backup          只备份数据库到项目之外的 newpoject_backups\db 后退出，不导入不构建不启动
echo   /dist            离线产物模式：用 node 直接服务 web\dist，不装依赖不构建（部署包内用这个）
echo   /fetch-images    菜品图缺失时调用 scripts 下的图片补齐脚本（仅用已缓存候选图，不联网）
echo   /skip-import     跳过建库与数据导入（仅启动服务）
echo   /dry-run         只体检：检查环境、数据库、图片与服务状态，不导入不构建不启动
echo   /help          显示本帮助
echo.
echo 示例：
echo   deploy.bat                 完整部署（构建前端 + 导入数据 + 打开浏览器）
echo   deploy.bat /dev            开发模式部署（推荐首次冷启动使用）
echo   deploy.bat /dry-run        部署前体检
echo   deploy.bat /backup         单独备份数据库（改数据结构或演示数据前建议先跑一次）
if "%UNKNOWN%"=="" exit /b 0
exit /b 1

:no_powershell
echo [错误] 未找到 Windows PowerShell：%PS%
echo [建议] 本脚本依赖系统自带的 powershell.exe，请确认系统组件未被裁剪。
pause >nul
exit /b 1

:no_script
echo [错误] 未找到部署主逻辑脚本：%SCRIPT%
echo [建议] 请确认 deploy.bat 位于项目根目录，且 scripts\deploy.ps1 与其一同存在。
pause >nul
exit /b 1

:describe
if not "%~1"=="0" echo 退出码：%~1
if "%~1"=="0" echo 结果：执行成功；若带 /dry-run 表示体检通过且未做任何改动，否则前后端均已通过健康检查。
if "%~1"=="1" echo 退出码：1 结果：前置检查未通过（Java / Node / npm / 项目文件缺失）。
if "%~1"=="2" echo 退出码：2 结果：数据库探测失败（MySQL 未启动、端口不通或账号密码不正确）。
if "%~1"=="3" echo 退出码：3 结果：数据库建库、SQL 导入或数据库备份失败（/backup 模式失败也是 3）。
if "%~1"=="4" echo 退出码：4 结果：前端依赖安装或构建失败。
if "%~1"=="5" echo 退出码：5 结果：后端或前端服务启动失败（端口冲突 / 窗口启动异常）。
if "%~1"=="6" echo 退出码：6 结果：健康检查超时，服务端口就绪但接口未通过校验。
exit /b 0
