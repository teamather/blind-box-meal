[CmdletBinding()]
param(
    [string]$Root = '',
    [string]$From = '',
    [switch]$List,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

function Write-Info { param([string]$M) Write-Host ('[信息] ' + $M); }
function Write-Ok { param([string]$M) Write-Host ('[成功] ' + $M) -ForegroundColor Green; }
function Write-Warn { param([string]$M) Write-Host ('[警告] ' + $M) -ForegroundColor Yellow; }
function Write-Fail { param([string]$M) Write-Host ('[失败] ' + $M) -ForegroundColor Red; }

function Stop-WithAdvice {
    param([string]$Summary, [string]$Advice, [int]$Code)
    Write-Fail $Summary
    if ($Advice -ne '') { Write-Host ('[建议] ' + $Advice) -ForegroundColor Yellow }
    exit $Code
}

function Assert-PathUnderRoot {
    param([string]$Path, [string]$AllowedRoot, [string]$Reason)
    if ([string]::IsNullOrWhiteSpace($Path)) {
        throw ('拒绝操作：路径为空。空串会被解析成当前目录（2026-11-04 清空工作区就是这么发生的）。原因：' + $Reason)
    }
    if (-not [System.IO.Path]::IsPathRooted($Path)) {
        throw ('拒绝操作：' + $Path + ' 不是绝对路径。原因：' + $Reason)
    }
    $full = [System.IO.Path]::GetFullPath($Path).TrimEnd('\')
    if ($full.Length -le 3) { throw ('拒绝操作：目标 ' + $full + ' 贴着盘根。原因：' + $Reason) }
    $rootFull = [System.IO.Path]::GetFullPath($AllowedRoot).TrimEnd('\')
    if ($full -ieq $rootFull) { throw ('拒绝操作：目标就是保留根本身。原因：' + $Reason) }
    if (-not $full.ToLower().StartsWith($rootFull.ToLower() + '\')) {
        throw ('拒绝操作：' + $full + ' 不在允许范围 ' + $rootFull + ' 之内。原因：' + $Reason)
    }
    return $full
}

function Run-Capture {
    param([string]$CommandLine, [string]$WorkDir)
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        if ($WorkDir -ne '') { Push-Location -LiteralPath $WorkDir }
        try {
            # 带空格的路径必须走调用运算符 &，否则 PS 把引号串当表达式解析
            $global:LASTEXITCODE = 0
            $out = Invoke-Expression ('& ' + $CommandLine + ' 2>&1')
            $code = $LASTEXITCODE
            if ($null -eq $code) { $code = 1 }
            return @{ Code = $code; Text = (($out | Out-String).Trim()) }
        } catch {
            return @{ Code = 1; Text = $_.Exception.Message }
        } finally {
            if ($WorkDir -ne '') { Pop-Location }
        }
    } finally {
        $ErrorActionPreference = $old
    }
}

function Resolve-DbConfig {
    param([string]$RootPath)
    $yml = Join-Path $RootPath 'server\src\main\resources\application.yml'
    if (-not (Test-Path -LiteralPath $yml)) {
        Stop-WithAdvice -Summary '找不到 application.yml：' -Advice ('确认项目根是 ' + $RootPath) -Code 1
    }
    $text = [System.IO.File]::ReadAllText($yml)
    $envUrl = $env:SPRING_DATASOURCE_URL
    if ([string]::IsNullOrWhiteSpace($envUrl)) { $envUrl = $env:DB_URL }
    if ([string]::IsNullOrWhiteSpace($envUrl)) { $envUrl = $text }
    $m = [regex]::Match($envUrl, 'jdbc:mysql://([^:/]+):(\d+)/([A-Za-z0-9_]+)')
    if (-not $m.Success) {
        Stop-WithAdvice -Summary '解析不到 jdbc:mysql 连接串。' -Advice '检查环境变量 DB_URL 是否形如 jdbc:mysql://localhost:3306/blind_box_meal' -Code 1
    }
    $user = $env:SPRING_DATASOURCE_USERNAME
    if ([string]::IsNullOrWhiteSpace($user)) { $user = $env:DB_USERNAME }
    if ([string]::IsNullOrWhiteSpace($user)) { $user = 'root' }
    $pass = $env:SPRING_DATASOURCE_PASSWORD
    if ($null -eq $pass) { $pass = $env:DB_PASSWORD }
    if ($null -eq $pass) { $pass = '' }
    return @{
        Host = '127.0.0.1'
        Port = [int]$m.Groups[2].Value
        Name = $m.Groups[3].Value
        User = $user
        Pass = $pass
    }
}

function Resolve-MySqlBin {
    param([string]$Name)
    $c = Get-Command $Name -ErrorAction SilentlyContinue
    if ($c -ne $null) { return $c.Source }
    foreach ($r in @('C:\Program Files\MySQL', 'C:\Program Files (x86)\MySQL', 'D:\Program Files\MySQL')) {
        if (-not (Test-Path -LiteralPath $r)) { continue }
        $found = @(Get-ChildItem -LiteralPath $r -Recurse -Filter $Name -ErrorAction SilentlyContinue | Select-Object -First 1)
        if ($found.Count -gt 0) { return $found[0].FullName }
    }
    return ''
}

function Test-Port {
    param([int]$Port)
    try {
        $cli = New-Object System.Net.Sockets.TcpClient
        $iar = $cli.BeginConnect('127.0.0.1', $Port, $null, $null)
        $ok = $iar.AsyncWaitHandle.WaitOne(600, $false)
        if ($ok -and $cli.Connected) { $cli.Close(); return $true }
        $cli.Close()
        return $false
    } catch { return $false }
}

function Select-DbPort {
    param($Cfg)
    if (Test-Port -Port $Cfg.Port) { return $Cfg.Port }
    foreach ($alt in @(3306, 3316)) {
        if (($alt -ne $Cfg.Port) -and (Test-Port -Port $alt)) {
            Write-Warn ('application.yml 指向的端口 ' + $Cfg.Port + ' 未监听，改用 ' + $alt)
            return $alt
        }
    }
    Stop-WithAdvice -Summary ('MySQL 端口 ' + $Cfg.Port + ' 与备用 3306/3316 都没有监听。') -Advice '先启动数据库服务，或跑 deploy.bat /dry-run 看体检结论。' -Code 2
}

function Dump-Db {
    param($Cfg, [int]$Port, [string]$Tag, [string]$BackupDir, [string]$Stage)
    $dumper = Resolve-MySqlBin -Name 'mysqldump.exe'
    if ($dumper -eq '') {
        Write-Fail '未找到 mysqldump.exe，无法在覆盖数据前留一份备份。'
        return ''
    }
    if (-not (Test-Path -LiteralPath $BackupDir)) { New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null }
    $ts = Get-Date -Format 'yyyyMMdd-HHmmss'
    $file = Assert-PathUnderRoot -Path (Join-Path $BackupDir ($Tag + '-' + $ts + '-' + $Cfg.Name + '.sql')) `
        -AllowedRoot (Split-Path -Parent $BackupDir) -Reason '备份必须落在项目之外的备份根内'
    $prev = $env:MYSQL_PWD
    $env:MYSQL_PWD = $Cfg.Pass
    try {
        $tail = '--single-transaction --routines --events --default-character-set=utf8mb4 -h 127.0.0.1 -P ' `
            + $Port + ' -u' + $Cfg.User + ' ' + $Cfg.Name
        $r = Run-Capture -CommandLine ('"' + $dumper + '" ' + $tail + ' > "' + $file + '"') -WorkDir ''
        if (($r.Code -ne 0) -or (-not (Test-Path -LiteralPath $file)) -or ((Get-Item -LiteralPath $file).Length -lt 200)) {
            Write-Fail ('备份失败（退出码 ' + $r.Code + '）：' + $r.Text)
            return ''
        }
    } finally {
        $env:MYSQL_PWD = $prev
    }
    Write-Ok ('已备份当前库：' + $file + '（' + [Math]::Round((Get-Item -LiteralPath $file).Length / 1KB, 1) + ' KB）')
    return $file
}

function Query-Db {
    param($Cfg, [int]$Port, [string]$Sql)
    $cli = Resolve-MySqlBin -Name 'mysql.exe'
    if ($cli -eq '') { return @{ Code = 1; Text = '未找到 mysql.exe'; Lines = @() } }
    $prev = $env:MYSQL_PWD
    $env:MYSQL_PWD = $Cfg.Pass
    try {
        $cmd = '"' + $cli + '" --connect-timeout=5 -h 127.0.0.1 -P ' + $Port + ' -u' + $Cfg.User `
            + ' -D ' + $Cfg.Name + ' -N --default-character-set=utf8mb4 -e "' + $Sql + '"'
        $r = Run-Capture -CommandLine $cmd -WorkDir ''
        $lines = @()
        foreach ($ln in ($r.Text -split "`n")) { if ($ln.Trim() -ne '') { $lines += $ln.Trim() } }
        return @{ Code = $r.Code; Text = $r.Text; Lines = $lines }
    } finally {
        $env:MYSQL_PWD = $prev
    }
}

if ($Root -eq '') { $Root = (New-Object System.IO.DirectoryInfo -ArgumentList (Split-Path -Parent $PSScriptRoot)).FullName }
$Root = (New-Object System.IO.DirectoryInfo -ArgumentList $Root).FullName.TrimEnd('\')
$projectName = (New-Object System.IO.DirectoryInfo -ArgumentList $Root).Name
$backupRoot = Join-Path (Split-Path -Parent $Root) ($projectName + '_backups')
$backupDir = Join-Path $backupRoot 'db'

Write-Host '============================================================'
Write-Host '  菜品盲盒点餐系统 - 数据库回滚（用备份文件覆盖现有库）'
Write-Host '============================================================'
Write-Host ('项目根目录：' + $Root)
Write-Host ('备份目录：  ' + $backupDir + '（在项目之外）')
Write-Host ''

if (-not (Test-Path -LiteralPath $backupDir)) {
    Stop-WithAdvice -Summary '备份目录还不存在：' -Advice ('先跑 deploy.bat /backup 生成第一份备份。预期位置：' + $backupDir) -Code 1
}
$dumps = @(Get-ChildItem -LiteralPath $backupDir -Filter '*.sql' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
if ($dumps.Count -eq 0) {
    Stop-WithAdvice -Summary '备份目录里没有任何 .sql 备份。' -Advice '跑 deploy.bat /backup 生成一份后再回来。' -Code 1
}

if ($List) {
    Write-Host '可用备份（最新在前）：'
    $i = 0
    foreach ($f in $dumps) {
        $i++
        Write-Host ('  [' + $i + '] ' + $f.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss') + '  ' + [Math]::Round($f.Length / 1KB, 1) + ' KB  ' + $f.Name)
    }
    Write-Host ''
    Write-Host ('用其中第 1 份回滚：rollback.bat /from "' + (Join-Path $backupDir $dumps[0].Name) + '"')
    Write-Host ('只看不做（打印计划与校验）：rollback.bat /dry-run /from "<上面的路径>"')
    exit 0
}

$target = ''
if ($From -eq '') {
    $target = $dumps[0].FullName
    Write-Warn ('未指定 /from，默认取最新一份备份：' + $target)
} elseif (Test-Path -LiteralPath $From) {
    $target = (Get-Item -LiteralPath $From).FullName
} else {
    $guess = Join-Path $backupDir $From
    if (Test-Path -LiteralPath $guess) { $target = (Get-Item -LiteralPath $guess).FullName }
    else {
        Stop-WithAdvice -Summary ('找不到备份文件：' + $From) -Advice '先用 rollback.bat /list 看可用备份，再整段复制路径传给 /from。' -Code 1
    }
}

$body = [System.IO.File]::ReadAllText($target)
if ($body.Length -lt 200) {
    Stop-WithAdvice -Summary ('备份文件过小（' + $body.Length + ' 字符），判定不可信，拒绝导入。') -Advice '换一份备份，或重新用 deploy.bat /backup 生成。' -Code 1
}
$hasCreate = ($body -match 'CREATE TABLE')
$hasInsert = ($body -match 'INSERT INTO')
if (-not $hasCreate) {
    Stop-WithAdvice -Summary '备份文件里没有 CREATE TABLE 语句，不像一份结构完整的 mysqldump。' -Advice '确认这份文件是 mysqldump 的原始输出，不要手工裁剪。' -Code 1
}
Write-Ok ('备份文件校验通过：CREATE TABLE ' + ([regex]::Matches($body, 'CREATE TABLE').Count) + ' 处，INSERT INTO ' + ([regex]::Matches($body, 'INSERT INTO').Count) + ' 处')

$cfg = Resolve-DbConfig -RootPath $Root
$port = Select-DbPort -Cfg $cfg
Write-Info ('目标库：' + $cfg.Name + ' @ 127.0.0.1:' + $port + '（用户 ' + $cfg.User + '，密码 ***）')

$before = Query-Db -Cfg $cfg -Port $port -Sql 'select count(*) from dish'
$beforeOrders = Query-Db -Cfg $cfg -Port $port -Sql 'select count(*) from orders'
Write-Info ('回滚前现场：菜品 ' + $(if ($before.Code -eq 0) { $before.Lines[0] } else { '查询失败' }) + ' 条，订单 ' + $(if ($beforeOrders.Code -eq 0) { $beforeOrders.Lines[0] } else { '查询失败' }) + ' 条')

if ($DryRun) {
    Write-Host ''
    Write-Info '试运行：不导入。计划依次执行——'
    Write-Info ('  1) mysqldump 备份当前库到 ' + $backupDir + '\pre-rollback-<时间戳>-' + $cfg.Name + '.sql')
    Write-Info ('  2) mysql -D ' + $cfg.Name + ' -e "source ' + $target + '"')
    Write-Info '  3) 复核 dish / orders 行数并打印'
    Write-Info '备份失败会直接中止，不会执行第 2 步。'
    exit 0
}

Write-Host ''
Write-Warn ('即将用 ' + (Split-Path -Leaf $target) + ' 覆盖库 ' + $cfg.Name + '：备份里存在的表会被删除重建，现有数据以备份内容为准。')
$answer = Read-Host '确认无误请输入 yes，其他任意输入取消'
if ($answer -ne 'yes') {
    Write-Info '已取消，未做任何改动。'
    exit 0
}

$pre = Dump-Db -Cfg $cfg -Port $port -Tag 'pre-rollback' -BackupDir $backupDir -Stage '回滚前'
if ($pre -eq '') {
    Stop-WithAdvice -Summary '已中止：覆盖数据前的备份没成功，本脚本不允许无备份回滚。' -Advice '先跑 deploy.bat /backup 排查 mysqldump 是否可用。' -Code 3
}

$cli = Resolve-MySqlBin -Name 'mysql.exe'
if ($cli -eq '') {
    Stop-WithAdvice -Summary '未找到 mysql.exe。' -Advice '安装 MySQL 后重试，或把 mysql.exe 所在目录加入 PATH。' -Code 2
}
$prev = $env:MYSQL_PWD
$env:MYSQL_PWD = $cfg.Pass
try {
    $fwd = $target.Replace('\', '/')
    $r = Run-Capture -CommandLine ('"' + $cli + '" --connect-timeout=5 -h 127.0.0.1 -P ' + $port + ' -u' + $cfg.User `
        + ' -D ' + $cfg.Name + ' --default-character-set=utf8mb4 -e "source ' + $fwd + '"') -WorkDir ''
    if ($r.Code -ne 0) {
        Write-Host $r.Text
        Stop-WithAdvice -Summary '导入失败，现有库未被完全改动前已停止。' -Advice ('可用刚才那份现场备份回到回滚前状态：mysql -D ' + $cfg.Name + ' --default-character-set=utf8mb4 -e "source ' + $pre + '"') -Code 3
    }
} finally {
    $env:MYSQL_PWD = $prev
}

$after = Query-Db -Cfg $cfg -Port $port -Sql 'select count(*) from dish'
$afterOrders = Query-Db -Cfg $cfg -Port $port -Sql 'select count(*) from orders'
$afterUsers = Query-Db -Cfg $cfg -Port $port -Sql 'select count(*) from user'
Write-Host ''
Write-Ok '导入完成，回滚后核对：'
Write-Host ('  菜品 dish   回滚前 ' + $(if ($before.Code -eq 0) { $before.Lines[0] } else { '?' }) + '  ->  现在 ' + $(if ($after.Code -eq 0) { $after.Lines[0] } else { '?' }))
Write-Host ('  订单 orders 回滚前 ' + $(if ($beforeOrders.Code -eq 0) { $beforeOrders.Lines[0] } else { '?' }) + '  ->  现在 ' + $(if ($afterOrders.Code -eq 0) { $afterOrders.Lines[0] } else { '?' }))
Write-Host ('  账号 user   现在 ' + $(if ($afterUsers.Code -eq 0) { $afterUsers.Lines[0] } else { '?' }))
Write-Host ''
Write-Info ('回滚前的现场已留档：' + $pre + '（万一这份备份不是你要的，用它就能退回）')
Write-Info '数据即时生效，后端不需要重启；浏览器刷新即可。'
exit 0
