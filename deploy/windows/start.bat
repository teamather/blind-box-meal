@echo off
setlocal EnableExtensions
chcp 936 >nul
title 菜品盲盒点餐系统 - 一键启动
set "ROOT=%~dp0..\..\"
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"

set "NO_BROWSER=0"
set "NO_PAUSE=0"

:parse_args
if "%~1"=="" goto args_done
if /I "%~1"=="/nobrowser" set "NO_BROWSER=1"
if /I "%~1"=="/nopause" set "NO_PAUSE=1"
shift
goto parse_args

:args_done
set "ROOT=%ROOT:~0,-1%"
set "SERVER=%ROOT%\server"
set "WEB=%ROOT%\web"
set "SERVER_START=%SERVER:\=/%"
set "WEB_START=%WEB:\=/%"
set "TMP=%ROOT%\.tmp2"
set "LOCK=%TMP%\start.lock"
set "PORTFILE=%TMP%\frontend.port"
set "BACKEND_PORT=8080"
set "FRONTEND="
set "FRONTEND_UP=0"
set "BACKEND_UP=0"
set "BACKEND_STARTED=0"
set "FRONTEND_STARTED=0"
set "LOCKED=0"
set "LOCK_STALE=0"
set "TRIES=0"
if not exist "%TMP%" mkdir "%TMP%" >nul 2>nul

echo ============================================
echo   菜品盲盒点餐系统 - 一键启动
echo ============================================
echo.

where java >nul 2>nul
if errorlevel 1 goto no_java
where node >nul 2>nul
if errorlevel 1 goto no_node
where npm.cmd >nul 2>nul
if errorlevel 1 goto no_npm
if not exist "%SERVER%\mvnw.cmd" goto no_project
if not exist "%WEB%\package.json" goto no_project

call :port_in_use 3306
if errorlevel 1 goto no_mysql

call :port_in_use %BACKEND_PORT%
if not errorlevel 1 set "BACKEND_UP=1"

if exist "%PORTFILE%" set /p FRONTEND=<"%PORTFILE%"
if not defined FRONTEND goto find_frontend
call :port_in_use %FRONTEND%
if errorlevel 1 goto frontend_port_stale
call :check_our_frontend %FRONTEND%
if errorlevel 1 goto frontend_port_stale
set "FRONTEND_UP=1"
goto frontend_ready

:frontend_port_stale
set "FRONTEND="
call :find_existing_frontend
if defined FRONTEND goto frontend_ready
goto choose_frontend

:find_frontend
call :find_existing_frontend
if defined FRONTEND goto frontend_ready
goto choose_frontend

:choose_frontend
for %%P in (5173 5174 5175 5176 5177 5178) do call :try_port %%P
if not defined FRONTEND goto no_frontend_port
:frontend_ready

if "%BACKEND_UP%"=="1" if "%FRONTEND_UP%"=="1" goto all_running

if exist "%LOCK%" call :check_lock
if "%LOCK_STALE%"=="1" del "%LOCK%" >nul 2>nul
if exist "%LOCK%" goto lock_busy
> "%LOCK%" echo %DATE% %TIME%
set "LOCKED=1"

call :port_in_use %BACKEND_PORT%
if errorlevel 1 goto backend_down_locked
set "BACKEND_UP=1"
goto backend_checked_locked
:backend_down_locked
set "BACKEND_UP=0"
:backend_checked_locked

if "%FRONTEND_UP%"=="1" call :verify_frontend_locked
if not defined FRONTEND goto choose_frontend_locked
if "%BACKEND_UP%"=="1" if "%FRONTEND_UP%"=="1" goto all_running
goto frontend_locked_ready

:choose_frontend_locked
for %%P in (5173 5174 5175 5176 5177 5178) do call :try_port %%P
if not defined FRONTEND goto no_frontend_port
goto frontend_locked_ready

:frontend_locked_ready
if "%BACKEND_UP%"=="1" goto backend_started
echo [启动] 正在启动后端 Spring Boot...
start "盲盒-后端" /D "%SERVER_START%" cmd /k "call mvnw.cmd spring-boot:run"
set "BACKEND_STARTED=1"
:backend_started

if "%FRONTEND_UP%"=="1" goto frontend_started
echo [启动] 正在启动前端 Vite - 端口 %FRONTEND% ...
start "盲盒-前端" /D "%WEB_START%" cmd /k "call npm-dev.bat %FRONTEND%"
> "%PORTFILE%" echo %FRONTEND%
set "FRONTEND_STARTED=1"
:frontend_started

if "%BACKEND_STARTED%"=="1" goto wait_backend
goto backend_ready

:wait_backend
echo [等待] 等待后端 8080 就绪...
set /a TRIES=0
:wait_backend_loop
call :port_in_use %BACKEND_PORT%
if not errorlevel 1 goto backend_port_up
set /a TRIES+=1
if %TRIES% GEQ 120 goto backend_timeout
"%PS%" -NoProfile -Command "Start-Sleep -Seconds 2" >nul 2>&1
goto wait_backend_loop
:backend_port_up
"%PS%" -NoProfile -Command "Start-Sleep -Seconds 3" >nul 2>&1
:backend_ready

if "%FRONTEND_STARTED%"=="1" goto wait_frontend
goto frontend_ready2

:wait_frontend
echo [等待] 等待前端 %FRONTEND% 就绪...
set /a TRIES=0
:wait_frontend_loop
call :port_in_use %FRONTEND%
if not errorlevel 1 goto frontend_ready2
set /a TRIES+=1
if %TRIES% GEQ 120 goto frontend_timeout
"%PS%" -NoProfile -Command "Start-Sleep -Seconds 2" >nul 2>&1
goto wait_frontend_loop

:frontend_ready2
goto all_running

:all_running
> "%PORTFILE%" echo %FRONTEND%
if "%LOCKED%"=="1" del "%LOCK%" >nul 2>nul
set "LOCKED=0"
echo.
echo [就绪] 后端 http://localhost:8080
echo [就绪] 前端 http://localhost:%FRONTEND%
echo.
echo 演示账号（仅本地演示，上线前必须修改）：
echo   管理员 admin / 顾客 test / 商家 shop1 / 商家 shop2
echo   口令见 README「演示账号」或 server\src\main\resources\data.sql
echo.
echo 提示：关闭本窗口不会停止服务，请保留“盲盒-后端 / 盲盒-前端”窗口。
echo 提示：如果端口 5173 被其他项目占用，本脚本会自动使用 5174 及之后的空闲端口。
echo.
if "%NO_BROWSER%"=="1" goto finish
start "" "http://localhost:%FRONTEND%"
:finish
if "%NO_PAUSE%"=="1" exit /b 0
echo 按任意键关闭此启动窗口...
pause >nul
exit /b 0

:no_java
echo [错误] 未找到 Java，请安装 JDK 17 或更高版本并加入 PATH。
goto fail_no_lock

:no_node
echo [错误] 未找到 Node.js，请安装 Node.js 18 或更高版本并加入 PATH。
goto fail_no_lock

:no_npm
echo [错误] 未找到 npm，请检查 Node.js 安装是否完整。
goto fail_no_lock

:no_mysql
echo [错误] MySQL 3306 端口未监听，请先启动 MySQL 服务。
goto fail_no_lock

:no_project
echo [错误] 未在预期目录找到 server/mvnw.cmd 或 web/package.json。
echo 请确认本文件位于项目根目录。
goto fail_no_lock

:no_frontend_port
echo [错误] 5173-5178 端口都被占用，找不到可用前端端口。
goto fail

:lock_busy
echo [提示] 另一个 start.bat 正在启动，请稍候再试。
echo 如果确认没有启动窗口，请删除文件：%LOCK%
goto fail_no_lock

:backend_timeout
echo [错误] 后端启动超时，请查看“盲盒-后端”窗口里的日志。
goto fail

:frontend_timeout
echo [错误] 前端启动超时，请查看“盲盒-前端”窗口里的日志。
goto fail

:fail
if "%LOCKED%"=="1" del "%LOCK%" >nul 2>nul
set "LOCKED=0"
if "%NO_PAUSE%"=="1" exit /b 1
echo.
echo 启动失败。按任意键关闭...
pause >nul
exit /b 1

:fail_no_lock
if "%NO_PAUSE%"=="1" exit /b 1
echo.
echo 按任意键关闭...
pause >nul
exit /b 1

:check_lock
set "LOCK_STALE=0"
if not exist "%LOCK%" exit /b 0
"%PS%" -NoProfile -Command "$f=Get-Item -LiteralPath '%LOCK%' -ErrorAction SilentlyContinue; if ($f -eq $null) { exit 0 }; if (((Get-Date)-$f.LastWriteTime).TotalMinutes -gt 8) { exit 0 } else { exit 1 }" >nul 2>&1
if not errorlevel 1 set "LOCK_STALE=1"
exit /b 0

:port_in_use
"%PS%" -NoProfile -Command "if (Get-NetTCPConnection -LocalPort %1 -State Listen -ErrorAction SilentlyContinue) { exit 0 } else { exit 1 }" >nul 2>&1
if errorlevel 1 exit /b 1
exit /b 0

:find_existing_frontend
if defined FRONTEND exit /b 0
for %%P in (5173 5174 5175 5176 5177 5178) do call :try_existing_frontend %%P
exit /b 0

:try_existing_frontend
if defined FRONTEND exit /b 0
call :port_in_use %1
if errorlevel 1 exit /b 0
call :check_our_frontend %1
if errorlevel 1 exit /b 0
set "FRONTEND=%1"
set "FRONTEND_UP=1"
exit /b 0

:try_port
if defined FRONTEND exit /b 0
call :port_in_use %1
if errorlevel 1 set "FRONTEND=%1"
exit /b 0

:check_our_frontend
"%PS%" -NoProfile -Command "$found=$false; Get-CimInstance Win32_Process | Where-Object { $_.Name -eq 'node.exe' -and $_.CommandLine -like '*newpoject*' -and $_.CommandLine -like '*vite*' -and $_.CommandLine -like '*--port*%1*' } | ForEach-Object { $found=$true }; if ($found) { exit 0 } else { exit 1 }" >nul 2>&1
if errorlevel 1 exit /b 1
exit /b 0

:verify_frontend_locked
call :port_in_use %FRONTEND%
if errorlevel 1 goto verify_frontend_fail
call :check_our_frontend %FRONTEND%
if errorlevel 1 goto verify_frontend_fail
set "FRONTEND_UP=1"
exit /b 0
:verify_frontend_fail
set "FRONTEND_UP=0"
set "FRONTEND="
exit /b 0
