[CmdletBinding()]
param(
    [string]$Root = '',
    [switch]$Json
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

function Get-DemoCredential {
    $p = Join-Path $Root 'server\src\main\resources\data.sql'
    if (-not (Test-Path -LiteralPath $p)) { return @{ User = 'test'; Password = '' } }
    $t = [System.IO.File]::ReadAllText($p)
    $m = [regex]::Match($t, "'admin'\s*,\s*'([^']*)'")
    if (-not $m.Success) { $m = [regex]::Match($t, "\(\s*\d+\s*,\s*'[^']+'\s*,\s*'([^']*)'") }
    if (-not $m.Success) { return @{ User = 'test'; Password = '' } }
    return @{ User = 'admin'; Password = $m.Groups[1].Value }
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

$script:Pass = 0
$script:Warn = 0
$script:Bad = 0
$script:Rows = @()

function Add-Row {
    param([string]$Item, [string]$Expect, [string]$Actual, [string]$Verdict, [string]$Fix)
    $script:Rows += [pscustomobject]@{ Item = $Item; Expect = $Expect; Actual = $Actual; Verdict = $Verdict; Fix = $Fix }
    $color = 'Green'
    if ($Verdict -like '*警告*') { $color = 'Yellow' }
    if ($Verdict -like '*失败*') { $color = 'Red' }
    Write-Host ('[' + $Item + '] 预期 ' + $Expect + ' | 实际 ' + $Actual + ' | ') -NoNewline
    Write-Host $Verdict -ForegroundColor $color
    if (($Verdict -like '*失败*') -or ($Verdict -like '*警告*')) {
        if ($Fix -ne '') { Write-Host ('    处理：' + $Fix) -ForegroundColor Yellow }
        if ($Verdict -like '*失败*') { $script:Bad++ } else { $script:Warn++ }
    } else { $script:Pass++ }
}

Write-Host '============================================================'
Write-Host '  菜品盲盒点餐系统 - 状态体检（只读，不写任何文件、不改任何服务）'
Write-Host '============================================================'
Write-Host ('项目根目录：' + $Root)
Write-Host ''

# 1 关键文件
foreach ($f in @('server\pom.xml', 'web\package.json', 'scripts\deploy.ps1',
                'server\src\main\resources\schema.sql', 'server\src\main\resources\data.sql',
                'server\src\main\resources\data_bulk.sql', 'docs\部署说明.md')) {
    $p = Join-Path $Root $f
    if (Test-Path -LiteralPath $p) {
        Add-Row -Item '文件' -Expect '存在' -Actual $f -Verdict '[成功] 在' -Fix ''
    } else {
        Add-Row -Item '文件' -Expect '存在' -Actual $f -Verdict '[失败] 缺失' -Fix ('从快照 ' + $backupRoot + ' 或 git 恢复：git checkout -- "' + $f + '"')
    }
}

# 2 运行时
$java = Run-Capture -CommandLine 'java -version' -WorkDir ''
$javaVer = ''
if ($java.Text -match '"([^"]+)"') { $javaVer = $matches[1] }
if ($java.Code -eq 0 -and $javaVer -match '^(17|18|19|20|21|2[2-9])') {
    Add-Row -Item 'Java' -Expect '>=17' -Actual $javaVer -Verdict '[成功] 可用' -Fix ''
} else {
    Add-Row -Item 'Java' -Expect '>=17' -Actual $(if ($javaVer -eq '') { '未检测到 java' } else { $javaVer }) -Verdict '[失败] 不满足' -Fix '安装 JDK 21 并配好 PATH，或跑 deploy.bat /dry-run'
}
$node = Run-Capture -CommandLine 'node -v' -WorkDir ''
if ($node.Code -eq 0) {
    Add-Row -Item 'Node' -Expect '>=18' -Actual $node.Text -Verdict '[成功] 可用' -Fix ''
} else {
    Add-Row -Item 'Node' -Expect '>=18' -Actual '未检测到 node' -Verdict '[失败] 不满足' -Fix '安装 Node.js LTS 后重跑'
}

# 3 端口与归属
foreach ($probe in @(@(8080, '后端 Spring Boot'), @(5173, '前端 Vite 开发'), @(4173, '前端构建预览'), @(3306, 'MySQL 主'), @(3316, 'MySQL 备用实例'))) {
    $port = $probe[0]
    $label = $probe[1]
    if (Test-Port -Port $port) {
        $owner = ''
        try {
            $conns = @(netstat -ano | Select-String ('TCP\s+.*:' + $port + '\s.*LISTENING'))
            if ($conns.Count -gt 0) {
                $pid2 = ($conns[0].ToString().Trim() -split '\s+')[-1]
                $proc = Get-Process -Id $pid2 -ErrorAction SilentlyContinue
                if ($proc -ne $null) { $owner = $proc.ProcessName + '(PID ' + $pid2 + ')' }
            }
        } catch { }
        Add-Row -Item '端口' -Expect $label -Actual ($port.ToString() + ' 已监听 ' + $owner) -Verdict '[成功] 在跑' -Fix ''
    } else {
        Add-Row -Item '端口' -Expect $label -Actual ($port.ToString() + ' 未监听') -Verdict '[警告] 没起' -Fix ('需要它的话跑 deploy.bat' + $(if ($port -eq 5173) { ' /dev' } else { '' }))
    }
}

# 4 后端接口健康（预期 200 且 code=0）
$backend = 'http://localhost:8080'
$cred = Get-DemoCredential
if ($cred.Password -eq '') {
    Add-Row -Item '后端健康' -Expect 'POST /api/auth/login -> 200 且 code=0' -Actual '未从 data.sql 读到演示账号口令，跳过登录校验' -Verdict '[警告] 跳过' -Fix '确认 server\src\main\resources\data.sql 存在且含演示用户'
} else {
    try {
        $body = '{"username":"' + $cred.User + '","password":"' + $cred.Password + '"}'
        $resp = Invoke-WebRequest -Uri ($backend + '/api/auth/login') -Method Post -ContentType 'application/json' -Body $body -TimeoutSec 6 -UseBasicParsing
        $code = ''
        if ($resp.Content -match '"code"\s*:\s*(\d+)') { $code = $matches[1] }
        if ($resp.StatusCode -eq 200 -and $code -eq '0') {
            Add-Row -Item '后端健康' -Expect 'POST /api/auth/login -> 200 且 code=0' -Actual ('HTTP 200 code=' + $code) -Verdict '[成功] 接口通' -Fix ''
        } else {
            Add-Row -Item '后端健康' -Expect '200 且 code=0' -Actual ('HTTP ' + $resp.StatusCode + ' code=' + $code) -Verdict '[失败] 返回异常' -Fix '看后端窗口日志或 .tmp2\deploy.log 里步骤 8 的输出'
        }
    } catch {
        Add-Row -Item '后端健康' -Expect 'POST /api/auth/login -> 200' -Actual '请求发不出去（后端未启动）' -Verdict '[失败] 未就绪' -Fix '跑 deploy.bat，或手动：cd server && mvnw.cmd spring-boot:run'
    }
}

# 5 前端页面
$fePort = 0
if (Test-Port -Port 4173) { $fePort = 4173 } elseif (Test-Port -Port 5173) { $fePort = 5173 }
if ($fePort -gt 0) {
    try {
        $r = Invoke-WebRequest -Uri ('http://localhost:' + $fePort + '/') -TimeoutSec 6 -UseBasicParsing
        Add-Row -Item '前端页面' -Expect 'GET / -> 200' -Actual ('端口 ' + $fePort + ' HTTP ' + $r.StatusCode) -Verdict '[成功] 可访问' -Fix ''
        try {
            $api = Invoke-WebRequest -Uri ('http://localhost:' + $fePort + '/api/shops') -TimeoutSec 6 -UseBasicParsing
            Add-Row -Item '前端代理' -Expect '/api 转发到后端（未登录应返回 401）' -Actual ('HTTP ' + $api.StatusCode) -Verdict '[成功] 代理在转发' -Fix ''
        } catch {
            $st = ''
            if ($_.Exception.Response -ne $null) { $st = [int]$_.Exception.Response.StatusCode }
            if ($st -eq 401) {
                Add-Row -Item '前端代理' -Expect '/api 返回 401 表示已转发到后端' -Actual 'HTTP 401' -Verdict '[成功] 代理在转发' -Fix ''
            } else {
                Add-Row -Item '前端代理' -Expect '/api 转发到后端' -Actual ('HTTP ' + $(if ($st -eq '') { '无响应' } else { $st })) -Verdict '[失败] 代理未生效' -Fix '确认 web\vite.config.js 的 preview.proxy 与 server.proxy 都指向 8080'
            }
        }
    } catch {
        Add-Row -Item '前端页面' -Expect 'GET / -> 200' -Actual ('端口 ' + $fePort + ' 无响应') -Verdict '[失败] 打不开' -Fix '跑 deploy.bat 重启前端'
    }
} else {
    Add-Row -Item '前端页面' -Expect '4173 或 5173 有服务' -Actual '都没有' -Verdict '[警告] 前端未启动' -Fix '跑 deploy.bat（默认构建预览）或 deploy.bat /dev'
}

# 6 数据库与数据量
try {
    $cfg = Resolve-DbConfig -RootPath $Root
    $port = Select-DbPort -Cfg $cfg
    $cnt = @{}
    foreach ($t in @('dish', 'shop', 'box_tier', 'user', 'orders')) {
        $q = Query-Db -Cfg $cfg -Port $port -Sql ('select count(*) from ' + $t)
        if (($q.Code -eq 0) -and ($q.Lines.Count -gt 0)) { $cnt[$t] = $q.Lines[0] } else { $cnt[$t] = '?' }
    }
    $qi = Query-Db -Cfg $cfg -Port $port -Sql 'select count(*) from dish where image is not null and length(image) > 0'
    if (($qi.Code -eq 0) -and ($qi.Lines.Count -gt 0)) { $cnt['withimg'] = $qi.Lines[0] } else { $cnt['withimg'] = '?' }
    if ($cnt['dish'] -ne '?') {
        Add-Row -Item '数据库' -Expect '可连接并统计' -Actual ($cfg.Name + ':' + $port + ' dish=' + $cnt['dish'] + ' shop=' + $cnt['shop'] + ' tier=' + $cnt['box_tier'] + ' user=' + $cnt['user'] + ' orders=' + $cnt['orders']) -Verdict '[成功] 正常' -Fix ''
        $dishN = 0
        [int]::TryParse($cnt['dish'], [ref]$dishN) | Out-Null
        if ($dishN -ge 240) {
            Add-Row -Item '菜品数' -Expect '>=240（批量数据已导入）' -Actual $cnt['dish'] -Verdict '[成功] 达标' -Fix ''
        } else {
            Add-Row -Item '菜品数' -Expect '>=240' -Actual $cnt['dish'] -Verdict '[警告] 批量数据未导入' -Fix '跑 deploy.bat（会自动补导 data_bulk.sql）'
        }
        $imgN = 0
        [int]::TryParse($cnt['withimg'], [ref]$imgN) | Out-Null
        if ($imgN -ge 232) {
            Add-Row -Item '带图菜品' -Expect '232' -Actual $cnt['withimg'] -Verdict '[成功] 图片已回填' -Fix ''
        } else {
            Add-Row -Item '带图菜品' -Expect '232' -Actual $cnt['withimg'] -Verdict '[警告] 图片回填不完整' -Fix '跑 deploy.bat /fetch-images 用已缓存候选图补齐'
        }
    } else {
        Add-Row -Item '数据库' -Expect '可连接并统计' -Actual $(if ($q.Text -eq '') { '查询无输出' } else { $q.Text }) -Verdict '[失败] 查询失败' -Fix '确认环境变量 DB_USERNAME/DB_PASSWORD 与库名，或跑 deploy.bat /dry-run'
    }
} catch {
    Add-Row -Item '数据库' -Expect '可连接并统计' -Actual $_.Exception.Message -Verdict '[失败] 连不上' -Fix '启动 MySQL 服务后重试'
}

# 7 菜品图片资源
$dishDir = Join-Path $Root 'server\uploads\dishes'
$manifest = Join-Path $Root 'scripts\data\image_manifest.json'
if ((Test-Path -LiteralPath $dishDir) -and (Test-Path -LiteralPath $manifest)) {
    $actual = @(Get-ChildItem -LiteralPath $dishDir -File | Where-Object { $_.Extension -match '^\.(jpg|jpeg|png|webp)$' }).Count
    $expected = 0
    try {
        $mj = Get-Content -LiteralPath $manifest -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($mj.items -ne $null) { $expected = @($mj.items).Count } else { $expected = @($mj).Count }
    } catch { }
    if (($expected -gt 0) -and ($actual -ge $expected)) {
        Add-Row -Item '菜品图片' -Expect ($expected.ToString() + ' 张（清单口径）') -Actual ($actual.ToString() + ' 张') -Verdict '[成功] 齐全' -Fix ''
    } else {
        Add-Row -Item '菜品图片' -Expect ($expected.ToString() + ' 张') -Actual ($actual.ToString() + ' 张') -Verdict '[失败] 缺 ' + [Math]::Max(0, $expected - $actual) + ' 张' -Fix '跑 deploy.bat（步骤 4 会点名缺哪些），或从快照恢复 server\uploads\dishes'
    }
} else {
    Add-Row -Item '菜品图片' -Expect 'uploads\dishes 与 image_manifest.json 都在' -Actual '有缺失' -Verdict '[警告] 无法核对' -Fix '检查 server\uploads\dishes 与 scripts\data\image_manifest.json'
}

# 8 备份
if (Test-Path -LiteralPath $backupDir) {
    $dumps = @(Get-ChildItem -LiteralPath $backupDir -Filter '*.sql' -File | Sort-Object LastWriteTime -Descending)
    if ($dumps.Count -gt 0) {
        Add-Row -Item '数据库备份' -Expect '至少 1 份' -Actual ($dumps.Count.ToString() + ' 份，最新 ' + $dumps[0].LastWriteTime.ToString('yyyy-MM-dd HH:mm') + ' / ' + [Math]::Round($dumps[0].Length / 1KB, 1) + ' KB') -Verdict '[成功] 可回滚' -Fix ''
    } else {
        Add-Row -Item '数据库备份' -Expect '至少 1 份' -Actual '0 份' -Verdict '[警告] 还没备份过' -Fix '跑 deploy.bat /backup 生成第一份'
    }
} else {
    Add-Row -Item '数据库备份' -Expect '目录存在' -Actual ($backupDir + ' 不存在') -Verdict '[警告] 还没备份过' -Fix '跑 deploy.bat /backup'
}

# 9 git
$gitDir = Join-Path $Root '.git'
if (Test-Path -LiteralPath $gitDir) {
    $head = Run-Capture -CommandLine ('git -C "' + $Root + '" rev-parse --short HEAD') -WorkDir ''
    $dirty = Run-Capture -CommandLine ('git -C "' + $Root + '" status --porcelain') -WorkDir ''
    $state = $(if ($dirty.Text -eq '') { '干净' } else { ($dirty.Text -split "`n").Count.ToString() + ' 项未提交改动' })
    Add-Row -Item 'git' -Expect '有版本控制' -Actual ('HEAD ' + $head.Text + '，工作区' + $state) -Verdict '[成功] 可回滚代码' -Fix ''
} else {
    Add-Row -Item 'git' -Expect '有版本控制' -Actual '没有 .git' -Verdict '[警告] 代码无法回滚' -Fix '在项目根执行 git init && git add -A && git commit'
}

Write-Host ''
Write-Host '---------------- 汇总 ----------------'
Write-Host ('通过 ' + $script:Pass + ' 项，警告 ' + $script:Warn + ' 项，失败 ' + $script:Bad + ' 项')
if ($Json) {
    $script:Rows | ConvertTo-Json -Depth 3
}
if ($script:Bad -gt 0) {
    Write-Host '存在失败项：按上面每条「处理」里的命令做，再重跑 status.bat。' -ForegroundColor Red
    exit 1
}
if ($script:Warn -gt 0) {
    Write-Host '没有失败项，但有警告：服务没起或数据没齐，按需处理即可。' -ForegroundColor Yellow
    exit 0
}
Write-Host '全部通过。' -ForegroundColor Green
exit 0
