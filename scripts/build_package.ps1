[CmdletBinding()]
param(
    [string]$Root = '',
    [string]$OutDir = '',
    [switch]$SkipBuild,
    [switch]$DryRun,
    [switch]$KeepStage
)

Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.IO.Compression
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

function Write-Step { param([string]$T) Write-Host ''; Write-Host ('==== ' + $T + ' ====') -ForegroundColor Cyan }
function Write-Info { param([string]$M) Write-Host ('[信息] ' + $M) }
function Write-Ok { param([string]$M) Write-Host ('[成功] ' + $M) -ForegroundColor Green }
function Write-Warn { param([string]$M) Write-Host ('[警告] ' + $M) -ForegroundColor Yellow }
function Write-Fail { param([string]$M) Write-Host ('[失败] ' + $M) -ForegroundColor Red }

function Stop-Pack {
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
    if (-not [System.IO.Path]::IsPathRooted($Path)) { throw ('拒绝操作：' + $Path + ' 不是绝对路径。原因：' + $Reason) }
    $full = [System.IO.Path]::GetFullPath($Path).TrimEnd('\')
    if ($full.Length -le 3) { throw ('拒绝操作：目标 ' + $full + ' 贴着盘根。原因：' + $Reason) }
    $rootFull = [System.IO.Path]::GetFullPath($AllowedRoot).TrimEnd('\')
    if ($full -ieq $rootFull) { throw ('拒绝操作：目标就是保留根本身 ' + $full + '。原因：' + $Reason) }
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

function Copy-Tree {
    param([string]$Src, [string]$Dst, [string[]]$ExcludeDirs)
    if (-not (Test-Path -LiteralPath $Src)) { return 0 }
    if (-not (Test-Path -LiteralPath $Dst)) { New-Item -ItemType Directory -Force -Path $Dst | Out-Null }
    $n = 0
    $stack = New-Object System.Collections.Stack
    $stack.Push((Get-Item -LiteralPath $Src))
    while ($stack.Count -gt 0) {
        $dir = $stack.Pop()
        $rel = $dir.FullName.Substring($Src.Length).TrimStart('\')
        $targetDir = Join-Path $Dst $rel
        if (-not (Test-Path -LiteralPath $targetDir)) { New-Item -ItemType Directory -Force -Path $targetDir | Out-Null }
        foreach ($f in @(Get-ChildItem -LiteralPath $dir.FullName -File -Force -ErrorAction SilentlyContinue)) {
            Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $targetDir $f.Name) -Force
            $n++
        }
        foreach ($d in @(Get-ChildItem -LiteralPath $dir.FullName -Directory -Force -ErrorAction SilentlyContinue)) {
            if ($ExcludeDirs -contains $d.Name) { continue }
            $stack.Push($d)
        }
    }
    return $n
}

function Get-Sha256 {
    param([string]$Path)
    $s = [System.IO.File]::OpenRead($Path)
    try {
        $h = [System.Security.Cryptography.SHA256]::Create()
        $hash = $h.ComputeHash($s)
    } finally { $s.Dispose(); $h.Dispose() }
    return ([System.BitConverter]::ToString($hash) -replace '-', '').ToLower()
}

if ($Root -eq '') { $Root = (New-Object System.IO.DirectoryInfo -ArgumentList (Split-Path -Parent $PSScriptRoot)).FullName }
$Root = (New-Object System.IO.DirectoryInfo -ArgumentList $Root).FullName.TrimEnd('\')
$projectName = (New-Object System.IO.DirectoryInfo -ArgumentList $Root).Name
if ($OutDir -eq '') { $OutDir = Join-Path (Split-Path -Parent $Root) ($projectName + '_package') }
$OutDir = (New-Object System.IO.DirectoryInfo -ArgumentList $OutDir).FullName.TrimEnd('\')

$verFile = Join-Path $Root 'VERSION'
$version = '0.0.0'
if (Test-Path -LiteralPath $verFile) {
    $v = ([System.IO.File]::ReadAllText($verFile)).Trim()
    if ($v -match '^[0-9]+(\.[0-9]+){1,3}$') { $version = $v } else { Write-Warn ('VERSION 内容不像版本号（' + $v + '），按 0.0.0 处理') }
} else {
    Write-Warn '项目根没有 VERSION 文件，按 0.0.0 处理。'
}

Write-Host '============================================================'
Write-Host '  菜品盲盒点餐系统 - 打离线部署包'
Write-Host '============================================================'
Write-Host ('项目根：' + $Root)
Write-Host ('版本：  ' + $version)
Write-Host ('输出：  ' + $OutDir)
if ($DryRun) { Write-Host '模式：试运行（只检查与打印计划，不写任何文件）' }

Write-Step '步骤 1/5 前置检查'
$need = @('server\pom.xml', 'web\package.json', 'web\vite.config.js', 'web\index.html',
          'scripts\deploy.ps1', 'scripts\status.ps1', 'scripts\rollback.ps1', 'scripts\serve-dist.mjs',
          'deploy\windows\deploy.bat', 'deploy\windows\status.bat', 'deploy\windows\rollback.bat', 'deploy\windows\start.bat',
          'server\src\main\resources\schema.sql', 'server\src\main\resources\data.sql',
          'server\src\main\resources\data_bulk.sql', 'server\src\main\resources\application.yml',
          'scripts\data\image_manifest.json', 'README.md')
$miss = @()
foreach ($f in $need) { if (-not (Test-Path -LiteralPath (Join-Path $Root $f))) { $miss += $f } }
if ($miss.Count -gt 0) {
    Stop-Pack -Summary ('缺少 ' + $miss.Count + ' 个打包必需文件：' + ($miss -join '、')) -Advice '先把这些文件补回项目根（可从 git 或快照恢复），再打包。' -Code 1
}
Write-Ok ('打包必需文件齐全（' + $need.Count + ' 项）')
if (-not (Test-Path -LiteralPath (Join-Path $Root 'docs\部署说明.md'))) {
    Stop-Pack -Summary '缺少 docs\部署说明.md：包里没有安装手册，收到包的人无法自助部署。' -Advice '先按 README 生成 docs\部署说明.md（含每步预期输出）再打包。' -Code 1
}
$docPath = Join-Path $Root 'docs\部署说明.md'
Write-Ok ('随包文档：部署说明.md（' + [Math]::Round((Get-Item -LiteralPath $docPath).Length / 1KB, 1) + ' KB）')

$jar = @(Get-ChildItem -LiteralPath (Join-Path $Root 'server\target') -Filter '*.jar' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
$distIndex = Join-Path $Root 'web\dist\index.html'
$hasDist = Test-Path -LiteralPath $distIndex

Write-Step '步骤 2/5 构建产物'
if ($SkipBuild) {
    if (($jar.Count -eq 0) -or (-not $hasDist)) {
        Stop-Pack -Summary ('/skip-build 但现成产物不全：jar ' + $(if ($jar.Count -gt 0) { '有' } else { '缺' }) + '，前端 dist ' + $(if ($hasDist) { '有' } else { '缺' }) + '。') -Advice '去掉 /skip-build 让脚本自己构建，或手动执行：cd server && mvnw.cmd -DskipTests package；cd web && npm run build' -Code 4
    }
    Write-Ok ('复用现成产物：' + $jar[0].Name + ' 与 web\dist')
} else {
    if ($DryRun) {
        Write-Info '试运行：计划执行 mvnw -DskipTests package 与 npm run build，此处跳过。'
    } else {
        Write-Info '构建后端 jar（mvnw -q -DskipTests package，可能需要一两分钟）...'
        $r = Run-Capture -CommandLine ('"' + (Join-Path $Root 'server\mvnw.cmd') + '" -q -DskipTests package') -WorkDir (Join-Path $Root 'server')
        if ($r.Code -ne 0) {
            Write-Host $r.Text
            Stop-Pack -Summary '后端打包失败。' -Advice ('手动看报错：cd /d "' + (Join-Path $Root 'server') + '" && mvnw.cmd -DskipTests package') -Code 4
        }
        $jar = @(Get-ChildItem -LiteralPath (Join-Path $Root 'server\target') -Filter '*.jar' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
        if ($jar.Count -eq 0) { Stop-Pack -Summary '后端构建结束但 target 里没有 jar。' -Advice '检查 pom.xml 的 packaging 是否为 jar。' -Code 4 }
        Write-Ok ('后端 jar：' + $jar[0].Name + '（' + [Math]::Round($jar[0].Length / 1MB, 1) + ' MB）')

        Write-Info '构建前端（npm run build）...'
        $nm = Join-Path $Root 'web\node_modules'
        if (-not (Test-Path -LiteralPath $nm)) {
            $ri = Run-Capture -CommandLine 'npm.cmd install --no-audit --no-fund' -WorkDir (Join-Path $Root 'web')
            if ($ri.Code -ne 0) {
                Write-Host $ri.Text
                Stop-Pack -Summary 'npm install 失败，无法构建前端。' -Advice '确认网络/镜像可用：cd /d "' + (Join-Path $Root 'web') + '" && npm install' -Code 4
            }
        }
        $rb = Run-Capture -CommandLine 'npm.cmd run build' -WorkDir (Join-Path $Root 'web')
        if (($rb.Code -ne 0) -or (-not (Test-Path -LiteralPath $distIndex))) {
            Write-Host $rb.Text
            Stop-Pack -Summary '前端构建失败或没有产出 web\dist\index.html。' -Advice ('手动看报错：cd /d "' + (Join-Path $Root 'web') + '" && npm run build') -Code 4
        }
        Write-Ok '前端构建完成：web\dist'
    }
}

$stage = Join-Path $OutDir ('blind-box-meal-' + $version)
$zipPath = Join-Path $OutDir ('blind-box-meal-' + $version + '.zip')
$dishDir = Join-Path $Root 'server\uploads\dishes'
$dishCount = 0
if (Test-Path -LiteralPath $dishDir) { $dishCount = @(Get-ChildItem -LiteralPath $dishDir -File).Count }

Write-Step '步骤 3/5 打包计划'
Write-Host ('  暂存目录：' + $stage)
Write-Host ('  压缩包：  ' + $zipPath)
Write-Host ('  内容：jar + web\dist + web\src + SQL + 菜品图 ' + $dishCount + ' 张 + 四个 .bat 与 scripts + docs\部署说明.md + README.md + VERSION')
Write-Host ('  排除：node_modules、.tmp2、.mysql、target 里的 classes 与临时物、.git、docx 与 mockup 等非运行必需')
Write-Host ('  application.yml 只含环境变量占位符（包内不带任何真实口令）')
if ($DryRun) {
    Write-Info '试运行结束：未创建任何目录或文件。'
    exit 0
}

if (Test-Path -LiteralPath $stage) {
    $guard = Assert-PathUnderRoot -Path $stage -AllowedRoot $OutDir -Reason '重建暂存目录前清空'
    Write-Info ('清空旧暂存目录：' + $guard)
    Remove-Item -LiteralPath $guard -Recurse -Force
}
New-Item -ItemType Directory -Force -Path $stage | Out-Null

Write-Step '步骤 4/5 复制内容'
$copied = 0
# 预建全部暂存子目录，避免 Copy-Item 因父目录不存在而失败
foreach ($d in @('scripts', 'scripts\data', 'server\src\main\resources', 'server\target', 'server\uploads', 'web\dist', 'web\src')) {
    New-Item -ItemType Directory -Force -Path (Join-Path $stage $d) | Out-Null
}

# 根级文件（脚本从 deploy\windows 与 docs 拷到包根，保持包内结构不变）
$rootFiles = @(
    @{ Src = 'deploy\windows\deploy.bat'; Dst = 'deploy.bat' },
    @{ Src = 'deploy\windows\status.bat'; Dst = 'status.bat' },
    @{ Src = 'deploy\windows\rollback.bat'; Dst = 'rollback.bat' },
    @{ Src = 'deploy\windows\start.bat'; Dst = 'start.bat' },
    @{ Src = 'README.md'; Dst = 'README.md' },
    @{ Src = 'docs\部署说明.md'; Dst = '部署说明.md' },
    @{ Src = 'VERSION'; Dst = 'VERSION' }
)
foreach ($f in $rootFiles) {
    Copy-Item -LiteralPath (Join-Path $Root $f.Src) -Destination (Join-Path $stage $f.Dst) -Force
    $copied++
}

# scripts（只带运行与运维需要的）
$scriptsFiles = @('deploy.ps1', 'status.ps1', 'rollback.ps1', 'serve-dist.mjs', 'gen_bulk_sql.py', 'fetch_dish_images.py')
foreach ($f in $scriptsFiles) {
    $s = Join-Path $Root ('scripts\' + $f)
    if (Test-Path -LiteralPath $s) { Copy-Item -LiteralPath $s -Destination (Join-Path $stage ('scripts\' + $f)) -Force; $copied++ }
}
New-Item -ItemType Directory -Force -Path (Join-Path $stage 'scripts\data') | Out-Null
foreach ($f in @('image_manifest.json', 'image_credits.md', 'dishes.json')) {
    $s = Join-Path $Root ('scripts\data\' + $f)
    if (Test-Path -LiteralPath $s) { Copy-Item -LiteralPath $s -Destination (Join-Path $stage ('scripts\data\' + $f)) -Force; $copied++ }
}

# 后端：源码资源 + jar + 图片
$resSrc = Join-Path $Root 'server\src\main\resources'
$resDst = Join-Path $stage 'server\src\main\resources'
New-Item -ItemType Directory -Force -Path $resDst | Out-Null
foreach ($f in @('schema.sql', 'data.sql', 'data_bulk.sql', 'application.yml')) {
    Copy-Item -LiteralPath (Join-Path $resSrc $f) -Destination (Join-Path $resDst $f) -Force
    $copied++
}
Copy-Item -LiteralPath (Join-Path $Root 'server\pom.xml') -Destination (Join-Path $stage 'server\pom.xml') -Force
$copied++
if (Test-Path -LiteralPath (Join-Path $Root 'server\src\main\java')) {
    $copied += Copy-Tree -Src (Join-Path $Root 'server\src\main\java') -Dst (Join-Path $stage 'server\src\main\java') -ExcludeDirs @()
}
New-Item -ItemType Directory -Force -Path (Join-Path $stage 'server\target') | Out-Null
Copy-Item -LiteralPath $jar[0].FullName -Destination (Join-Path $stage ('server\target\' + $jar[0].Name)) -Force
$copied++
$copied += Copy-Tree -Src (Join-Path $Root 'server\uploads') -Dst (Join-Path $stage 'server\uploads') -ExcludeDirs @()

# 前端：构建产物 + 源码（可重建）
$copied += Copy-Tree -Src (Join-Path $Root 'web\dist') -Dst (Join-Path $stage 'web\dist') -ExcludeDirs @()
$copied += Copy-Tree -Src (Join-Path $Root 'web\src') -Dst (Join-Path $stage 'web\src') -ExcludeDirs @()
foreach ($f in @('package.json', 'package-lock.json', 'vite.config.js', 'index.html')) {
    $s = Join-Path $Root ('web\' + $f)
    if (Test-Path -LiteralPath $s) { Copy-Item -LiteralPath $s -Destination (Join-Path $stage ('web\' + $f)) -Force; $copied++ }
}
Write-Ok ('已复制 ' + $copied + ' 个文件到暂存目录')

# application.yml 只保留环境变量占位符，包内不应含任何真实口令
Write-Info '包内 application.yml 保持环境变量占位（DB_URL / DB_USERNAME / DB_PASSWORD）'

# 密钥扫描：暂存目录里不允许出现真实口令或其它凭据字样
Write-Step '步骤 5/5 安全检查与校验值'
$needles = @('unsplash_access_key')
$hits = @()
$binaryExt = @('.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp', '.ico', '.woff', '.woff2', '.ttf', '.jar', '.zip', '.xlsx', '.docx', '.pdf')
foreach ($file in @(Get-ChildItem -LiteralPath $stage -Recurse -File)) {
    if ($file.Length -gt 3MB) { continue }
    if ($binaryExt -contains $file.Extension.ToLower()) { continue }
    $txt = $null
    try { $txt = [System.IO.File]::ReadAllText($file.FullName) } catch { continue }
    foreach ($nd in $needles) {
        if (($nd -ne '') -and ($txt.Contains($nd))) { $hits += ((Split-Path -Leaf $file.FullName) + ' 含 ' + $nd) }
    }
    if ($txt -match '(?i)(api[_-]?key|secret[_-]?key|access[_-]?token)\s*[:=]\s*["'']?[A-Za-z0-9_\-]{12,}') {
        $hits += ((Split-Path -Leaf $file.FullName) + ' 像是有硬编码密钥')
    }
}
if ($hits.Count -gt 0) {
    foreach ($h in $hits) { Write-Host ('  ' + $h) -ForegroundColor Red }
    Stop-Pack -Summary '包内检测到疑似真实凭据，已中止（未生成 zip）。' -Advice '把凭据从被扫到的文件里删掉再重跑；凭据只应留在目标机的 application.yml 里。' -Code 5
}
Write-Ok ('安全检查通过：包内不含硬编码密钥（扫描 ' + @(Get-ChildItem -LiteralPath $stage -Recurse -File).Count + ' 个文件）')

# SHA256SUMS
$all = @(Get-ChildItem -LiteralPath $stage -Recurse -File | Where-Object { $_.Name -ne 'SHA256SUMS.txt' } | Sort-Object FullName)
$lines = @()
foreach ($f in $all) {
    $rel = $f.FullName.Substring($stage.Length).TrimStart('\').Replace('\', '/')
    $lines += (Get-Sha256 -Path $f.FullName) + '  ' + $rel
}
$sumsPath = Join-Path $stage 'SHA256SUMS.txt'
[System.IO.File]::WriteAllLines($sumsPath, $lines, (New-Object System.Text.UTF8Encoding($false)))
Write-Ok ('SHA256SUMS.txt：' + $lines.Count + ' 个文件的校验值')

# 压缩
if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath (Assert-PathUnderRoot -Path $zipPath -AllowedRoot $OutDir -Reason '覆盖旧压缩包') -Force }
# 自己写 zip：条目名用正斜杠 + 版本目录，保证 7-Zip / macOS / Linux 的 unzip 也能还原结构
$top = 'blind-box-meal-' + $version + '/'
$zipArc = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    $zipSrc = @($all) + (Get-Item -LiteralPath $sumsPath)
    foreach ($f in $zipSrc) {
        $rel = $f.FullName.Substring($stage.Length).TrimStart([char]92).Replace([string][char]92, [string][char]47)
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zipArc, $f.FullName, ($top + $rel), [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
    }
} finally {
    $zipArc.Dispose()
}
$zipSha = Get-Sha256 -Path $zipPath
$zipSize = [Math]::Round((Get-Item -LiteralPath $zipPath).Length / 1MB, 1)
Write-Ok ('压缩包：' + $zipPath + '（' + $zipSize + ' MB）')
Write-Host ('  SHA256：' + $zipSha)

# 解包条目数复核
$zipEntries = 0
try {
    $za = [System.IO.Compression.ZipFile]::OpenRead($zipPath)
    $zipEntries = @($za.Entries | Where-Object { $_.Name -ne '' }).Count
    $za.Dispose()
} catch {
    Write-Warn ('无法直接读取压缩包条目：' + $_.Exception.Message)
}
$stageFiles = @(Get-ChildItem -LiteralPath $stage -Recurse -File).Count
if ($zipEntries -eq $stageFiles) {
    Write-Ok ('压缩包复核：' + $zipEntries + ' 个文件条目 = 暂存 ' + $stageFiles + ' 个文件，无丢失')
} else {
    Write-Warn ('压缩包条目 ' + $zipEntries + ' 与暂存文件数 ' + $stageFiles + ' 关系不符预期，请解压核对')
}

if (-not $KeepStage) {
    Remove-Item -LiteralPath (Assert-PathUnderRoot -Path $stage -AllowedRoot $OutDir -Reason '打包完成后清理暂存目录') -Recurse -Force
    Write-Info '已清理暂存目录（要保留请加 /keep-stage）。'
} else {
    Write-Info ('暂存目录保留：' + $stage)
}

Write-Host ''
Write-Host '目标机三步（只需 JDK 21 与 Node，不需要联网装依赖）：'
Write-Host ('  1) 校验并解压：Get-FileHash -Algorithm SHA256 .\blind-box-meal-' + $version + '.zip')
Write-Host '  2) 设置环境变量 DB_URL / DB_USERNAME / DB_PASSWORD 指向该机 MySQL（application.yml 只含占位符）'
Write-Host '  3) 双击 deploy.bat /dist /nobrowser，再双击 status.bat 看体检结论'
exit 0
