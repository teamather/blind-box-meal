# 菜品盲盒点餐系统 · 本机一键准备脚本（Windows）
# 作用：
#   1) 在项目内启动/复用独立的 MySQL 实例（端口 3316，root 口令取环境变量 DEV_MYSQL_ROOT_PASSWORD，数据目录 .mysql\）
#      —— 若本机 3306 的 MySQL root 密码未知或不想动它，用本脚本即可
#   2) 初始化数据库 blind_box_meal（执行 schema.sql + data.sql）
# 用法：  powershell -ExecutionPolicy Bypass -File scripts\dev-up.ps1
# 之后手动启动前后端（见 README「本机快速启动」）。

param(
    [string]$MysqldPath = 'C:\Program Files\MySQL\MySQL Server 9.0\bin\mysqld.exe',
    [int]$Port = 3316,
    [string]$RootPassword = $env:DEV_MYSQL_ROOT_PASSWORD
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($RootPassword)) {
    throw '请先设置环境变量 DEV_MYSQL_ROOT_PASSWORD（本机自包含 MySQL 的 root 口令），脚本不再使用内置弱口令。'
}
$root = Split-Path -Parent $PSScriptRoot   # 项目根目录
$dataDir = Join-Path $root '.mysql\data'
$mysqlBin = Split-Path -Parent $MysqldPath

if (-not (Test-Path $MysqldPath)) {
    Write-Error "未找到 mysqld：$MysqldPath`n请通过 -MysqldPath 指定本机 MySQL 安装路径"
}

# 1) 初始化数据目录（仅首次）
if (-not (Test-Path (Join-Path $dataDir 'mysql'))) {
    Write-Host '首次运行：初始化 MySQL 数据目录 ...'
    New-Item -ItemType Directory -Force -Path $dataDir | Out-Null
    & $Mysqld --initialize-insecure --datadir="$dataDir" --basedir="$(Split-Path -Parent $mysqlBin)"
    if ($LASTEXITCODE -ne 0) { Write-Error 'mysqld --initialize-insecure 失败' }
}

# 2) 若端口未被监听则启动实例
$listener = Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue
if (-not $listener) {
    Write-Host "启动 MySQL 实例（端口 $Port）..."
    Start-Process -FilePath $Mysqld -ArgumentList "--datadir=$dataDir", "--port=$Port", '--bind-address=127.0.0.1', '--mysqlx=OFF' -WindowStyle Hidden
    $ok = $false
    for ($i = 0; $i -lt 30; $i++) {
        Start-Sleep -Milliseconds 1000
        if (Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue) { $ok = $true; break }
    }
    if (-not $ok) { Write-Error "MySQL 未能监听端口 $Port" }
    Write-Host 'MySQL 已启动。'
} else {
    Write-Host "MySQL 已在端口 $Port 运行（PID $($listener[0].OwningProcess)）。"
}

# 3) 把 root 口令设为环境变量 DEV_MYSQL_ROOT_PASSWORD 的值
$env:MYSQL_PWD = ''
$mysqlCli = Join-Path $mysqlBin 'mysql.exe'
& $mysqlCli -h 127.0.0.1 -P $Port -u root -e "ALTER USER 'root'@'localhost' IDENTIFIED BY '$RootPassword'; FLUSH PRIVILEGES;" 2>$null
$env:MYSQL_PWD = $RootPassword

# 4) 建库 + 演示数据（幂等：存在则不重复执行）
$dbExists = & $mysqlCli -h 127.0.0.1 -P $Port -u root -N -e "SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name='blind_box_meal';"
if ($dbExists.Trim() -eq '0') {
    Write-Host '初始化数据库 blind_box_meal（schema.sql + data.sql）...'
    & $mysqlCli -h 127.0.0.1 -P $Port -u root --default-character-set=utf8mb4 -e "SOURCE $root\server\src\main\resources\schema.sql"
    & $mysqlCli -h 127.0.0.1 -P $Port -u root --default-character-set=utf8mb4 -e "SOURCE $root\server\src\main\resources\data.sql"
    Write-Host '数据库初始化完成。'
} else {
    Write-Host '数据库 blind_box_meal 已存在，跳过初始化（如需重置请先 DROP DATABASE）。'
}

Write-Host ''
Write-Host '================ 下一步 ================'
Write-Host "后端启动（8080，指向本机 3316 实例）："
Write-Host "  cd server"
Write-Host "  `$env:SPRING_DATASOURCE_URL='jdbc:mysql://localhost:$Port/blind_box_meal?useUnicode=true&characterEncoding=utf8&serverTimezone=Asia/Shanghai&useSSL=false&allowPublicKeyRetrieval=true'"
Write-Host "  `$env:SPRING_DATASOURCE_USERNAME='root'; `$env:SPRING_DATASOURCE_PASSWORD='<你的 DEV_MYSQL_ROOT_PASSWORD 值>'"
Write-Host "  .\mvnw.cmd spring-boot:run"
Write-Host '前端启动（5173）：'
Write-Host '  cd web'
Write-Host '  npm run dev'
Write-Host '验收走查：'
Write-Host '  node scripts/walkthrough.mjs   # 需后端 8080 已启动'
