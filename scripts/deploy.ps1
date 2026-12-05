[CmdletBinding()]
param(
    [string]$Root = '',
    [switch]$NoBrowser,
    [switch]$Dev,
    [switch]$Reset,
    [switch]$Backup,
    [switch]$Dist,
    [switch]$FetchImages,
    [switch]$SkipImport,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$script:LogFile = ''
$script:CmdSeq = 0
$script:Stage = '初始化'

function Add-LogLine {
    param([string]$Text)
    if ($script:LogFile -eq '') { return }
    try {
        $line = '[' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '] ' + $Text
        Add-Content -LiteralPath $script:LogFile -Value $line -Encoding UTF8
    } catch {
    }
}

function Write-Step {
    param([string]$Title)
    Write-Host ''
    Write-Host ('==== ' + $Title + ' ====') -ForegroundColor Cyan
    Add-LogLine ('==== ' + $Title + ' ====')
}

function Write-Info {
    param([string]$M)
    Write-Host ('[信息] ' + $M)
    Add-LogLine ('[信息] ' + $M)
}

function Write-Ok {
    param([string]$M)
    Write-Host ('[成功] ' + $M) -ForegroundColor Green
    Add-LogLine ('[成功] ' + $M)
}

function Write-Warn {
    param([string]$M)
    Write-Host ('[警告] ' + $M) -ForegroundColor Yellow
    Add-LogLine ('[警告] ' + $M)
}

function Write-Fail {
    param([string]$M)
    Write-Host ('[失败] ' + $M) -ForegroundColor Red
    Add-LogLine ('[失败] ' + $M)
}

function Stop-Deploy {
    param([string]$Summary, [string]$Advice, [int]$Code)
    Write-Fail $Summary
    if ($Advice -ne '') {
        Write-Host ('[建议] ' + $Advice) -ForegroundColor Yellow
        Add-LogLine ('[建议] ' + $Advice)
    }
    if ($script:LogFile -ne '') {
        Add-LogLine ('部署中止，退出码 ' + $Code)
        Write-Host ''
        Write-Host ('完整日志：' + $script:LogFile)
    }
    exit $Code
}

function Write-GbkFile {
    param([string]$Path, [string]$Content)
    $enc = [System.Text.Encoding]::GetEncoding(936)
    $text = $Content.Replace("`r`n", "`n").Replace("`n", "`r`n")
    [System.IO.File]::WriteAllText($Path, $text, $enc)
}

function Write-AsciiFile {
    param([string]$Path, [string]$Content)
    [System.IO.File]::WriteAllText($Path, $Content.Replace("`r`n", "`n").Replace("`n", "`r`n"), [System.Text.Encoding]::ASCII)
}

function Read-PlainTextFile {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return '' }
    $bytes = [System.IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -eq 0) { return '' }
    $text = [System.Text.Encoding]::GetEncoding(936).GetString($bytes)
    if ($text.Length -gt 20000) { $text = $text.Substring(0, 20000) }
    return $text.Trim()
}

function Invoke-Cmd {
    param([string]$CommandLine, [string]$WorkDir)
    $script:CmdSeq = $script:CmdSeq + 1
    $bat = Join-Path $script:TmpDir ('deploy-run-' + $script:CmdSeq + '.cmd')
    $outFile = Join-Path $script:TmpDir ('deploy-run-' + $script:CmdSeq + '.out.txt')
    $errFile = Join-Path $script:TmpDir ('deploy-run-' + $script:CmdSeq + '.err.txt')
    $body = '@echo off' + "`n" + 'chcp 936 >nul' + "`n"
    if ($WorkDir -ne '') { $body = $body + 'cd /d "' + $WorkDir + '"' + "`n" }
    $body = $body + $CommandLine + "`n"
    Write-GbkFile -Path $bat -Content $body
    $result = @{ Code = 1; Text = '' }
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        if (Test-Path -LiteralPath $outFile) { Remove-Item -LiteralPath $outFile -Force }
        if (Test-Path -LiteralPath $errFile) { Remove-Item -LiteralPath $errFile -Force }
        if ($WorkDir -ne '') {
            $proc = Start-Process -FilePath $bat -WorkingDirectory $WorkDir -NoNewWindow -Wait -PassThru -RedirectStandardOutput $outFile -RedirectStandardError $errFile
        } else {
            $proc = Start-Process -FilePath $bat -NoNewWindow -Wait -PassThru -RedirectStandardOutput $outFile -RedirectStandardError $errFile
        }
        $code = 1
        if ($proc -ne $null) { $code = $proc.ExitCode }
        $text = Read-PlainTextFile -Path $outFile
        $errText = Read-PlainTextFile -Path $errFile
        if ($errText -ne '') {
            if ($text -eq '') { $text = $errText } else { $text = $text + "`n" + $errText }
        }
        $result.Code = $code
        $result.Text = $text
        return $result
    } finally {
        $ErrorActionPreference = $old
        Remove-Item -LiteralPath $bat -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $outFile -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $errFile -Force -ErrorAction SilentlyContinue
    }
}

function Invoke-NpmLive {
    param([string]$WorkDir, [string[]]$NpmArgs)
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        if ($WorkDir -ne '') { Push-Location -LiteralPath $WorkDir }
        try {
            & npm.cmd @NpmArgs | Out-Host
            $code = $LASTEXITCODE
        } finally {
            if ($WorkDir -ne '') { Pop-Location }
        }
        return $code
    } finally {
        $ErrorActionPreference = $old
    }
}

function Clean-YmlScalar {
    param([string]$Raw)
    if ($null -eq $Raw) { return '' }
    $t = $Raw.Trim()
    if ($t.Length -eq 0) { return '' }
    if ($t.StartsWith('#')) { return '' }
    $q = $t.Substring(0, 1)
    if (($q -eq '"') -or ($q -eq "'")) {
        $end = $t.IndexOf($q, 1)
        if ($end -gt 0) { return $t.Substring(1, $end - 1) }
    }
    $idx = $t.IndexOf(' #')
    if ($idx -ge 0) { $t = $t.Substring(0, $idx) }
    $idx2 = $t.IndexOf("`t#")
    if ($idx2 -ge 0) { $t = $t.Substring(0, $idx2) }
    return $t.Trim()
}

function Read-YmlLines {
    param([string]$Path)
    $bytes = [System.IO.File]::ReadAllBytes($Path)
    $text = $null
    if (($bytes.Length -ge 3) -and ($bytes[0] -eq 0xEF) -and ($bytes[1] -eq 0xBB) -and ($bytes[2] -eq 0xBF)) {
        $text = [System.Text.Encoding]::UTF8.GetString($bytes, 3, $bytes.Length - 3)
    } else {
        $strict = [System.Text.Encoding]::GetEncoding(65001, [System.Text.EncoderFallback]::ExceptionFallback, [System.Text.DecoderFallback]::ExceptionFallback)
        try {
            $text = $strict.GetString($bytes)
        } catch {
            $text = [System.Text.Encoding]::GetEncoding(936).GetString($bytes)
        }
    }
    $text = $text.Replace("`r`n", "`n").Replace("`r", "`n")
    return @($text.Split("`n"))
}

function Get-YmlScalar {
    param([string[]]$Lines, [string[]]$Path)
    $parentIndent = -1
    $searchFrom = 0
    for ([int]$p = 0; $p -lt $Path.Length; $p++) {
        $key = $Path[$p]
        $isLast = ($p -eq ($Path.Length - 1))
        $matched = $false
        for ([int]$i = $searchFrom; $i -lt $Lines.Length; $i++) {
            $line = $Lines[$i]
            if ($line -match '^[ \t]*(#.*)?$') { continue }
            $m = [regex]::Match($line, '^(?<ind>[ \t]*)(?<key>[^:\t][^:]*):(?<rest>.*)$')
            if (-not $m.Success) { continue }
            $ind = $m.Groups['ind'].Value.Length
            $k = $m.Groups['key'].Value.Trim()
            if ($k.Contains('#')) { continue }
            if ($parentIndent -ge 0) {
                if ($ind -le $parentIndent) { break }
            }
            if ($k -eq $key) {
                $matched = $true
                $searchFrom = $i + 1
                if ($isLast) { return Clean-YmlScalar $m.Groups['rest'].Value }
                $parentIndent = $ind
                break
            }
        }
        if (-not $matched) { return $null }
    }
    return $null
}

function Test-PortListening {
    param([int]$Port)
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $conns = @(Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue)
        return ($conns.Count -gt 0)
    } catch {
        return $false
    } finally {
        $ErrorActionPreference = $old
    }
}

function Get-PortProcessInfo {
    param([int]$Port)
    $list = New-Object 'System.Collections.Generic.List[string]'
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $conns = @(Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue)
        foreach ($c in $conns) {
            $procId = [int]$c.OwningProcess
            if ($procId -le 0) { continue }
            try {
                $items = @(Get-CimInstance -ClassName Win32_Process -Filter ('ProcessId = ' + $procId) -ErrorAction SilentlyContinue)
                foreach ($q in $items) {
                    $cmd = ''
                    if ($q.CommandLine -ne $null) { $cmd = [string]$q.CommandLine }
                    $list.Add(([string]$q.Name) + ' || ' + $cmd)
                }
            } catch {
            }
        }
    } catch {
    } finally {
        $ErrorActionPreference = $old
    }
    return $list
}

function Test-OurBackendOnPort {
    param([int]$Port)
    $rootLower = $script:Root.ToLower()
    foreach ($info in (Get-PortProcessInfo -Port $Port)) {
        $low = $info.ToLower()
        if (-not $low.Contains($rootLower)) { continue }
        if ($low.Contains('spring-boot') -or $low.Contains('blind') -or $low.Contains('java') -or $low.Contains('mvnw')) { return $true }
    }
    return $false
}

function Test-OurFrontendOnPort {
    param([int]$Port)
    if (-not (Test-PortListening -Port $Port)) { return $false }
    $rootLower = $script:Root.ToLower()
    foreach ($info in (Get-PortProcessInfo -Port $Port)) {
        $low = $info.ToLower()
        if (-not $low.Contains('node')) { continue }
        if (-not $low.Contains($rootLower)) { continue }
        if ($low.Contains('vite') -or $low.Contains('npm-dev') -or $low.Contains('npm run') -or $low.Contains('npm.cmd') -or $low.Contains('serve-dist')) { return $true }
    }
    return $false
}

function Resolve-MySqlClient {
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $c = Get-Command mysql.exe -ErrorAction SilentlyContinue
        if ($c -ne $null) { return $c.Source }
        $c2 = Get-Command mysql -ErrorAction SilentlyContinue
        if ($c2 -ne $null) { return $c2.Source }
        $roots = @('C:\Program Files\MySQL', 'C:\Program Files (x86)\MySQL', 'D:\Program Files\MySQL', 'C:\mysql')
        foreach ($r in $roots) {
            if (-not (Test-Path -LiteralPath $r)) { continue }
            $found = @(Get-ChildItem -LiteralPath $r -Recurse -Filter 'mysql.exe' -ErrorAction SilentlyContinue | Select-Object -First 1)
            if ($found.Count -gt 0) { return $found[0].FullName }
        }
        return $null
    } finally {
        $ErrorActionPreference = $old
    }
}

function Invoke-MySqlRaw {
    param([string]$Arguments, [int]$Port)
    $cli = $script:MySqlCli
    $cmd = '"' + $cli + '" --connect-timeout=5 -h 127.0.0.1 -P ' + $Port + ' -u' + $script:DbUser + ' ' + $Arguments
    return Invoke-Cmd -CommandLine $cmd -WorkDir $script:Root
}

function Invoke-MySqlQuery {
    param([string]$Sql, [string]$Db)
    $tail = '--default-character-set=utf8mb4 -N -e "' + $Sql + '"'
    if ($Db -ne '') { $tail = '-D ' + $Db + ' ' + $tail }
    $r = Invoke-MySqlRaw -Arguments $tail -Port $script:DbPort
    $text = $r.Text
    $lines = @()
    if ($text -ne '') {
        foreach ($ln in ($text -split "`n")) {
            $t = $ln.Trim()
            if ($t -ne '') { $lines += $t }
        }
    }
    return @{ Code = $r.Code; Text = $text; Lines = $lines }
}

function Resolve-MySqlDump {
    param([string]$MysqlCliPath)
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        if ($MysqlCliPath -ne '') {
            $cand = Join-Path (Split-Path -Parent $MysqlCliPath) 'mysqldump.exe'
            if (Test-Path -LiteralPath $cand) { return $cand }
        }
        $c = Get-Command mysqldump.exe -ErrorAction SilentlyContinue
        if ($c -ne $null) { return $c.Source }
        $roots = @('C:\Program Files\MySQL', 'C:\Program Files (x86)\MySQL', 'D:\Program Files\MySQL', 'C:\mysql')
        foreach ($r in $roots) {
            if (-not (Test-Path -LiteralPath $r)) { continue }
            $found = @(Get-ChildItem -LiteralPath $r -Recurse -Filter 'mysqldump.exe' -ErrorAction SilentlyContinue | Select-Object -First 1)
            if ($found.Count -gt 0) { return $found[0].FullName }
        }
        return ''
    } finally {
        $ErrorActionPreference = $old
    }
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
    if ($full.Length -le 3) {
        throw ('拒绝操作：目标 ' + $full + ' 贴着盘根，风险不可控。原因：' + $Reason)
    }
    $rootFull = [System.IO.Path]::GetFullPath($AllowedRoot).TrimEnd('\')
    if ($full -ieq $rootFull) {
        throw ('拒绝操作：目标就是保留根本身 ' + $full + '。原因：' + $Reason)
    }
    if (-not $full.ToLower().StartsWith($rootFull.ToLower() + '\')) {
        throw ('拒绝操作：' + $full + ' 不在允许范围 ' + $rootFull + ' 之内。原因：' + $Reason)
    }
    return $full
}

function Prune-Backups {
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        if (-not (Test-Path -LiteralPath $script:BackupDir)) { return }
        $all = @(Get-ChildItem -LiteralPath $script:BackupDir -Filter '*.sql' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
        if ($all.Count -le $script:KeepBackups) { return }
        $victims = @($all | Select-Object -Skip $script:KeepBackups)
        foreach ($v in $victims) {
            $p = Assert-PathUnderRoot -Path $v.FullName -AllowedRoot $script:BackupRoot -Reason ('备份轮转，只保留最近 ' + $script:KeepBackups + ' 份')
            Remove-Item -LiteralPath $p -Force
            Write-Info ('已轮转更早的备份：' + (Split-Path -Leaf $p))
        }
    } finally {
        $ErrorActionPreference = $old
    }
}

function Backup-Database {
    param([string]$Tag)
    if ($DryRun) {
        Write-Info ('试运行模式：本应把 ' + $script:DbName + '（端口 ' + $script:DbPort + '）备份到 ' + $script:BackupDir + '，此处跳过。')
        return ''
    }
    $dumpCli = Resolve-MySqlDump -MysqlCliPath $script:MySqlCli
    if ($dumpCli -eq '') {
        Write-Fail '未找到 mysqldump.exe，无法在破坏性操作前备份数据库。'
        return $null
    }
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        if (-not (Test-Path -LiteralPath $script:BackupDir)) {
            New-Item -ItemType Directory -Force -Path $script:BackupDir | Out-Null
        }
        $ts = Get-Date -Format 'yyyyMMdd-HHmmss'
        $safeTag = ($Tag -replace '[^A-Za-z0-9_.-]', '-')
        $file = Assert-PathUnderRoot -Path (Join-Path $script:BackupDir ($safeTag + '-' + $ts + '-' + $script:DbName + '.sql')) `
            -AllowedRoot $script:BackupRoot -Reason '备份必须落在项目之外的备份根内'
        $prevPwd = $env:MYSQL_PWD
        $env:MYSQL_PWD = $script:DbPass
        $tail = '--single-transaction --routines --events --default-character-set=utf8mb4 -h 127.0.0.1 -P ' `
            + $script:DbPort + ' -u' + $script:DbUser + ' ' + $script:DbName
        $r = Invoke-Cmd -CommandLine ('"' + $dumpCli + '" ' + $tail + ' > "' + $file + '"') -WorkDir $script:Root
        if (($r.Code -ne 0) -or (-not (Test-Path -LiteralPath $file))) {
            Write-Fail ('mysqldump 失败（退出码 ' + $r.Code + '）：' + $r.Text)
            return $null
        }
        $size = (Get-Item -LiteralPath $file).Length
        if ($size -lt 200) {
            Write-Fail ('备份只有 ' + $size + ' 字节，判定为无效备份；已删除该文件并中止。')
            Remove-Item -LiteralPath (Assert-PathUnderRoot -Path $file -AllowedRoot $script:BackupRoot -Reason '清理无效备份') -Force
            return $null
        }
        Write-Ok ('数据库已备份：' + $file + '（' + [Math]::Round($size / 1KB, 1) + ' KB）')
        Set-Content -LiteralPath (Join-Path $script:BackupRoot 'LATEST.txt') -Value $file -Encoding UTF8
        Add-Content -LiteralPath (Join-Path $script:BackupRoot 'backup-index.txt') `
            -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + "`t" + $script:Stage + "`t" + $file + "`t" + $size) -Encoding UTF8
        Prune-Backups
        return $file
    } finally {
        $ErrorActionPreference = $old
        if ($null -ne $prevPwd) { $env:MYSQL_PWD = $prevPwd }
    }
}

function Test-MySqlReachable {
    param([int]$Port, [string]$User, [string]$Pass, [string]$Label)
    if (-not (Test-PortListening -Port $Port)) {
        Write-Info ('端口 ' + $Port + '（' + $Label + '）未监听，跳过。')
        return $false
    }
    $oldPwd = $env:MYSQL_PWD
    try {
        $env:MYSQL_PWD = $Pass
        $r = Invoke-MySqlRaw -Arguments '-N -e "select 1"' -Port $Port
        if ($r.Code -eq 0) { return $true }
        $msg = $r.Text
        if ($msg -ne '') {
            $msg = $msg.Replace($Pass, '***')
            if ($msg.Length -gt 200) { $msg = $msg.Substring(0, 200) }
        } else {
            $msg = '连接失败（无错误输出）'
        }
        Write-Info ('端口 ' + $Port + '（' + $Label + '）不可用：' + $msg)
        return $false
    } finally {
        $env:MYSQL_PWD = $oldPwd
    }
}

function Get-BaseNameFromRef {
    param([string]$Value)
    if ($Value -eq $null) { return '' }
    $v = [string]$Value
    $v = $v.Trim().Trim('"').Trim("'")
    if ($v -eq '') { return '' }
    $q = $v.IndexOf('?')
    if ($q -gt 0) { $v = $v.Substring(0, $q) }
    $v = $v.Replace('/', '\')
    $idx = $v.LastIndexOf('\')
    if ($idx -ge 0 -and $idx -lt ($v.Length - 1)) { $v = $v.Substring($idx + 1) }
    return $v
}

function Get-ManifestName {
    param($Item)
    if ($Item -eq $null) { return '' }
    if ($Item -is [string]) { return Get-BaseNameFromRef -Value $Item }
    $keys = @('file', 'filename', 'fileName', 'savedPath', 'localPath', 'local_path', 'dest', 'target', 'path', 'image', 'name')
    foreach ($k in $keys) {
        $p = $Item.PSObject.Properties[$k]
        if ($p -eq $null) { continue }
        $val = $p.Value
        if ($val -eq $null) { continue }
        if ($val -isnot [string]) { continue }
        $n = Get-BaseNameFromRef -Value $val
        if ($n -eq '') { continue }
        if (-not $n.Contains('.')) { continue }
        return $n
    }
    return ''
}

function Invoke-ImageCheck {
    $expected = New-Object 'System.Collections.Generic.List[string]'
    $manifestPath = Join-Path $script:ScriptsDir 'data\image_manifest.json'
    $manifestLoaded = $false
    if (Test-Path -LiteralPath $manifestPath) {
        try {
            $rawText = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8
            $json = $rawText | ConvertFrom-Json
            $items = $null
            if ($json -is [System.Array]) {
                $items = @($json)
            } else {
                foreach ($k in @('files', 'items', 'images', 'dishes', 'list', 'entries', 'data')) {
                    $p = $json.PSObject.Properties[$k]
                    if ($p -eq $null) { continue }
                    if ($p.Value -is [System.Array]) { $items = @($p.Value); break }
                }
                if ($items -eq $null) {
                    $names = @()
                    foreach ($prop in $json.PSObject.Properties) { $names += $prop.Name }
                    $items = @($names)
                }
            }
            foreach ($it in $items) {
                $n = Get-ManifestName -Item $it
                if ($n -ne '') { $expected.Add($n) }
            }
            $manifestLoaded = $true
            $declared = $json.PSObject.Properties['count']
            if (($declared -ne $null) -and ($declared.Value -is [int]) -and ($declared.Value -ne $expected.Count)) {
                Write-Info ('清单声明 count=' + $declared.Value + '，实际可解析条目 ' + $expected.Count + ' 条，按可解析条目比对。')
            }
        } catch {
            Write-Warn ('图片清单 image_manifest.json 解析失败（不作为错误）：' + $_.Exception.Message)
        }
    } else {
        Write-Info ('图片清单不存在：' + $manifestPath + '（批量数据生成后才会出现，跳过比对）')
    }

    $actual = @()
    if (Test-Path -LiteralPath $script:DishImgDir) {
        $actual = @(Get-ChildItem -LiteralPath $script:DishImgDir -File -ErrorAction SilentlyContinue)
    }
    $actualSet = @{}
    foreach ($f in $actual) { $actualSet[$f.Name.ToLower()] = $true }

    $missing = New-Object 'System.Collections.Generic.List[string]'
    foreach ($n in $expected) {
        if (-not $actualSet.ContainsKey($n.ToLower())) { $missing.Add($n) }
    }

    Write-Info ('菜品图目录：' + $script:DishImgDir + ' 实际图片 ' + $actual.Count + ' 张')
    if ($manifestLoaded) {
        Write-Info ('清单期望图片 ' + $expected.Count + ' 张')
        if ($missing.Count -eq 0) {
            Write-Ok ('图片资源齐全（清单 ' + $expected.Count + ' 张全部存在）')
        } else {
            Write-Warn ('缺少 ' + $missing.Count + ' 张图片')
            $show = 0
            foreach ($n in $missing) {
                if ($show -ge 10) {
                    Write-Info ('  ...另有 ' + ($missing.Count - 10) + ' 张未列出')
                    break
                }
                Write-Info ('  缺：' + $n)
                $show = $show + 1
            }
            if ($script:FetchImages) {
                Invoke-FetchImages
            } else {
                Write-Info ('如需自动抓取，请使用 /fetch-images 参数重跑（本脚本不会删除任何已有图片）。')
            }
        }
    }
    $script:ImgActualCount = $actual.Count
    $script:ImgExpectedCount = $expected.Count
    $script:ImgMissingCount = $missing.Count
}

function Invoke-FetchImages {
    $picked = $null
    $pickedArgs = ''
    foreach ($name in @('fetch_commons_images.py', 'fetch_dish_images.py')) {
        $cand = Join-Path $script:ScriptsDir $name
        if (Test-Path -LiteralPath $cand) {
            $picked = $cand
            if ($name -eq 'fetch_dish_images.py') { $pickedArgs = ' --apply' }
            break
        }
    }
    if ($picked -eq $null) {
        Write-Info ('抓取脚本不存在，跳过（scripts\fetch_commons_images.py 与 scripts\fetch_dish_images.py 均未找到）。')
        return
    }
    $py = $null
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        foreach ($cand in @('python', 'python3', 'py')) {
            $g = Get-Command $cand -ErrorAction SilentlyContinue
            if ($g -ne $null) { $py = $g.Source; break }
        }
    } finally {
        $ErrorActionPreference = $old
    }
    if ($py -eq $null) {
        Write-Warn ('未检测到 Python，跳过图片补齐。建议安装 Python 3 后重跑 /fetch-images。')
        return
    }
    Write-Info ('补齐图片：python ' + (Split-Path -Leaf $picked) + $pickedArgs + '（仅使用已缓存的候选图，不联网）')
    $r = Invoke-Cmd -CommandLine ('"' + $py + '" "' + $picked + '"' + $pickedArgs) -WorkDir $script:Root
    if ($r.Code -ne 0) {
        Write-Warn ('图片补齐未成功完成（退出码 ' + $r.Code + '），不影响部署，可稍后手动重试。')
        if ($r.Text -ne '') { Write-Info ('输出摘录：' + $r.Text.Replace("`n", ' | ')) }
    } else {
        Write-Ok ('图片补齐命令执行完成：' + (Split-Path -Leaf $picked))
        if ($r.Text -ne '') { Write-Info ('输出摘录：' + $r.Text.Replace("`n", ' | ')) }
    }
    Write-Info ('若候选缓存为空，需先联网抓取，请在项目根目录手动执行：python scripts\fetch_dish_images.py --provider commons')
}

function New-ServiceLauncher {
    param([string]$FileName, [string]$Title, [string]$WorkDir, [string[]]$RunLines)
    $path = Join-Path $script:TmpDir $FileName
    $body = '@echo off' + "`n" + 'chcp 936 >nul' + "`n" + 'title ' + $Title + "`n"
    $body = $body + 'cd /d "' + $WorkDir + '"' + "`n"
    foreach ($l in $RunLines) { $body = $body + $l + "`n" }
    $body = $body + 'echo.' + "`n" + 'echo [提示] 该窗口内进程已退出，日志保留在窗口中，关闭窗口即可停止服务。' + "`n"
    Write-GbkFile -Path $path -Content $body
    return $path
}

function Start-ServiceWindow {
    param([string]$Launcher, [string]$WorkDir)
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $proc = Start-Process -FilePath $env:ComSpec -ArgumentList @('/k', $Launcher) -WorkingDirectory $WorkDir -PassThru
        if ($proc -eq $null) { return $false }
        return $true
    } catch {
        Write-Warn ('启动独立窗口失败：' + $_.Exception.Message)
        return $false
    } finally {
        $ErrorActionPreference = $old
    }
}

function Get-DemoCredential {
    # 演示口令只保留在 data.sql 的演示用户插入语句里，这里读取一次用于健康检查
    $p = Join-Path $script:ResDir 'data.sql'
    if (-not (Test-Path -LiteralPath $p)) { return @{ User = 'admin'; Password = '' } }
    $t = [System.IO.File]::ReadAllText($p)
    $m = [regex]::Match($t, "'admin'\s*,\s*'([^']*)'")
    if (-not $m.Success) { $m = [regex]::Match($t, "\(\s*\d+\s*,\s*'[^']+'\s*,\s*'([^']*)'") }
    if (-not $m.Success) { return @{ User = 'admin'; Password = '' } }
    return @{ User = 'admin'; Password = $m.Groups[1].Value }
}

function Test-BackendApiOk {
    param([int]$MaxAttempts, [int]$GapSeconds)
    $url = 'http://127.0.0.1:' + $script:BackendPort + '/api/auth/login'
    if ($script:DemoPassword -eq '') {
        Write-Warn '未从 data.sql 读到演示账号口令，跳过登录健康校验（请确认演示数据已导入）。'
        return $true
    }
    $body = '{"username":"' + $script:DemoUser + '","password":"' + $script:DemoPassword + '"}'
    $attempt = 0
    $lastNote = ''
    while ($attempt -lt $MaxAttempts) {
        $attempt = $attempt + 1
        $ok = $false
        $old = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            $resp = Invoke-WebRequest -Uri $url -Method Post -ContentType 'application/json' -Body $body -TimeoutSec 10 -UseBasicParsing -ErrorAction Stop
            $txt = $resp.Content
            try {
                $bytes = $resp.RawContentStream.ToArray()
                $txt = [System.Text.Encoding]::UTF8.GetString($bytes)
            } catch {
            }
            $json = $null
            try { $json = $txt | ConvertFrom-Json } catch { }
            if ($resp.StatusCode -eq 200) {
                if ($json -ne $null -and $json.code -eq 0) { $ok = $true } else { $lastNote = 'HTTP 200 但 code 不为 0：' + $txt }
            } else {
                $lastNote = 'HTTP ' + [string]$resp.StatusCode
            }
        } catch {
            $resp2 = $_.Exception.Response
            if ($resp2 -ne $null) { $lastNote = 'HTTP ' + [string][int]$resp2.StatusCode } else { $lastNote = '请求异常：' + $_.Exception.Message }
        } finally {
            $ErrorActionPreference = $old
        }
        if ($ok) { return $true }
        if ($attempt -lt $MaxAttempts) {
            Write-Info ('登录校验未通过（第 ' + $attempt + ' 次，' + $lastNote + '），' + $GapSeconds + ' 秒后重试。')
            Start-Sleep -Seconds $GapSeconds
        }
    }
    $script:LastApiNote = $lastNote
    return $false
}

function Test-FrontendPageOk {
    param([int]$Port)
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $resp = Invoke-WebRequest -Uri ('http://127.0.0.1:' + $Port + '/') -Method Get -TimeoutSec 8 -UseBasicParsing -ErrorAction Stop
        if ($resp.StatusCode -ne 200) { return $false }
        return ($resp.Content -match '(?i)<title')
    } catch {
        return $false
    } finally {
        $ErrorActionPreference = $old
    }
}

function Get-FrontendApiProxyState {
    param([int]$Port)
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $resp = Invoke-WebRequest -Uri ('http://127.0.0.1:' + $Port + '/api/shops') -Method Get -TimeoutSec 8 -UseBasicParsing -ErrorAction Stop
        if ($resp.Content -match '(?i)<title') { return 'noprefix' }
        return 'ok'
    } catch {
        $r = $_.Exception.Response
        if ($r -ne $null) {
            $code = [int]$r.StatusCode
            if ($code -ge 400) { return 'ok' }
        }
        return 'unknown'
    } finally {
        $ErrorActionPreference = $old
    }
}

function Get-TableCountSafe {
    param([string]$Table)
    if ($Table -notmatch '^[A-Za-z0-9_]+$') { return -1 }
    $res = Invoke-MySqlQuery -Sql ('select count(*) from ' + $Table) -Db $script:DbName
    if ($res.Code -ne 0) { return -1 }
    if ($res.Lines.Count -eq 0) { return -1 }
    $num = 0
    if ([int]::TryParse($res.Lines[0], [ref]$num)) { return $num }
    return -1
}

if ($Root -eq '') {
    $Root = Split-Path -Parent $PSScriptRoot
}
$Root = (New-Object System.IO.DirectoryInfo -ArgumentList $Root).FullName.TrimEnd('\')
$script:Root = $Root
$script:ServerDir = Join-Path $Root 'server'
$script:WebDir = Join-Path $Root 'web'
$script:ScriptsDir = Join-Path $Root 'scripts'
$script:TmpDir = Join-Path $Root '.tmp2'
$script:ResDir = Join-Path $Root 'server\src\main\resources'
$script:DishImgDir = Join-Path $Root 'server\uploads\dishes'
$script:ProjectName = (New-Object System.IO.DirectoryInfo -ArgumentList $Root).Name
$script:BackupRoot = Join-Path (Split-Path -Parent $Root) ($script:ProjectName + '_backups')
$script:BackupDir = Join-Path $script:BackupRoot 'db'
$script:KeepBackups = 10
$script:PortFile = Join-Path $script:TmpDir 'frontend.port'
$script:BackendPort = 8080
$script:MySqlCli = ''
$script:DbHost = '127.0.0.1'
$script:DbPort = 3306
$script:DbUser = 'root'
$script:DbPass = ''
$script:DbName = 'blind_box_meal'
$script:DbKind = ''
$script:FetchImages = $FetchImages
$script:LastApiNote = ''
$script:ImgActualCount = 0
$script:ImgExpectedCount = 0
$script:ImgMissingCount = 0
$demoCred = Get-DemoCredential
$script:DemoUser = $demoCred.User
$script:DemoPassword = $demoCred.Password

if (-not (Test-Path -LiteralPath $script:TmpDir)) {
    New-Item -ItemType Directory -Force -Path $script:TmpDir | Out-Null
}
$script:LogFile = Join-Path $script:TmpDir 'deploy.log'

Write-Host '============================================================'
Write-Host '  菜品盲盒点餐系统 - Windows 11 一键部署'
Write-Host '============================================================'
Write-Host ('项目根目录：' + $Root)
Write-Host ('模式：' + $(if ($Dist) { '离线静态产物（serve-dist，不依赖 node_modules）' } elseif ($Dev) { '前端开发服务器' } else { '前端构建产物预览（vite preview）' }))
if ($DryRun) { Write-Host '模式：试运行（只检查，不导入、不构建、不启动）' }
Add-LogLine ('---------- 部署开始（参数 Dev=' + $Dev + ' Reset=' + $Reset + ' Backup=' + $Backup + ' Dist=' + $Dist + ' SkipImport=' + $SkipImport + ' FetchImages=' + $FetchImages + ' DryRun=' + $DryRun + '）----------')

$script:Stage = '步骤 1/8 前置检查'
Write-Step '步骤 1/8 前置检查'

$hasJarPre = @(Get-ChildItem -LiteralPath (Join-Path $script:ServerDir 'target') -Filter '*.jar' -File -ErrorAction SilentlyContinue).Count -gt 0
if (Test-Path -LiteralPath (Join-Path $script:ServerDir 'mvnw.cmd')) {
    Write-Info '检测到 mvnw.cmd，源码构建与 jar 直跑两条路都可用。'
} elseif ($hasJarPre) {
    Write-Info '未找到 mvnw.cmd，但 server\target 里已有 jar（离线部署包就是这种），后端可直接 java -jar。'
} else {
    Stop-Deploy -Summary '既没有 server\mvnw.cmd，也没有 server\target 里的 jar，后端无从启动。' -Advice '请确认在项目根（含 server、web 两个子目录）运行本脚本；离线包则要解压出完整的 server\target 目录。' -Code 1
}
if (-not (Test-Path -LiteralPath (Join-Path $script:WebDir 'package.json'))) {
    Stop-Deploy -Summary '未找到 web\package.json。' -Advice '请确认前端目录 web 完整存在后再运行。' -Code 1
}

$javaOk = $false
$javaG = Get-Command java -ErrorAction SilentlyContinue
if ($javaG -eq $null) {
    Stop-Deploy -Summary '未检测到 java 命令。' -Advice '请安装 JDK 17 或更高版本（推荐 JDK 17/21），并将其 bin 目录加入 PATH，然后重新打开命令行。' -Code 1
}
$jv = Invoke-Cmd -CommandLine 'java -version' -WorkDir $Root
$javaMajor = 0
$jvText = $jv.Text
if ($jvText -match 'version "(\d+)(?:\.(\d+))?') {
    $m1 = [int]$Matches[1]
    if ($m1 -eq 1 -and $Matches[2] -ne $null -and $Matches[2] -ne '') {
        $javaMajor = [int]$Matches[2]
    } else {
        $javaMajor = $m1
    }
}
if ($jv.Code -ne 0 -or $javaMajor -le 0) {
    Stop-Deploy -Summary 'java -version 执行失败。' -Advice '请检查 JAVA_HOME 与 PATH 配置。' -Code 1
}
if ($javaMajor -lt 17) {
    Stop-Deploy -Summary ('检测到 Java ' + $javaMajor + '，低于项目要求的 17。') -Advice '请安装 JDK 17+ 并把 PATH 指向它（可用 where java 确认命中的是哪个 JDK）。' -Code 1
}
Write-Ok ('Java 版本合格：主版本 ' + $javaMajor)

$nodeG = Get-Command node -ErrorAction SilentlyContinue
if ($nodeG -eq $null) {
    Stop-Deploy -Summary '未检测到 node 命令。' -Advice '请安装 Node.js 18 或更高版本（LTS 推荐），安装后重新打开命令行。' -Code 1
}
$nv = Invoke-Cmd -CommandLine 'node -v' -WorkDir $Root
$nodeMajor = 0
if ($nv.Text -match 'v(\d+)') { $nodeMajor = [int]$Matches[1] }
if ($nodeMajor -lt 18) {
    Stop-Deploy -Summary ('检测到 Node.js ' + $nodeMajor + '，低于前端要求的 18。') -Advice '请升级到 Node.js 18+（Vite 8 需要较新 Node）。' -Code 1
}
Write-Ok ('Node.js 版本合格：v' + $nodeMajor)

$npmG = Get-Command npm.cmd -ErrorAction SilentlyContinue
if ($Dist) {
    Write-Info '离线产物模式（/dist）不需要 npm，跳过该检查。'
} elseif ($npmG -eq $null) {
    $npmG = Get-Command npm -ErrorAction SilentlyContinue
}
if ($npmG -eq $null) {
    Stop-Deploy -Summary '未检测到 npm 命令。' -Advice '请确认 Node.js 安装完整（npm 随 Node 一起安装），或重装 Node.js。' -Code 1
}
$pv = Invoke-Cmd -CommandLine 'npm -v' -WorkDir $Root
Write-Ok ('npm 可用：' + $pv.Text.Replace("`n", ' '))

$script:Stage = '步骤 2/8 数据库探测'
Write-Step '步骤 2/8 数据库探测与选择'

$ymlPath = Join-Path $script:ResDir 'application.yml'
if (-not (Test-Path -LiteralPath $ymlPath)) {
    Stop-Deploy -Summary ('未找到配置文件：' + $ymlPath) -Advice '请确认后端资源目录存在，或先手动生成 application.yml。' -Code 2
}
$ymlLines = Read-YmlLines -Path $ymlPath
$spPort = Get-YmlScalar -Lines $ymlLines -Path @('server', 'port')

# 账号口令只从环境变量读取，不再把 application.yml 里的 ${...} 占位符当账号/口令
$dsUrl = $env:SPRING_DATASOURCE_URL
if ([string]::IsNullOrWhiteSpace($dsUrl)) { $dsUrl = $env:DB_URL }
if ([string]::IsNullOrWhiteSpace($dsUrl)) {
    $dsUrl = 'jdbc:mysql://localhost:3306/blind_box_meal?useUnicode=true&characterEncoding=utf8&serverTimezone=Asia/Shanghai&useSSL=false&allowPublicKeyRetrieval=true'
    Write-Warn '未设置 DB_URL / SPRING_DATASOURCE_URL，使用本地默认连接串。'
}
$dsUser = $env:SPRING_DATASOURCE_USERNAME
if ([string]::IsNullOrWhiteSpace($dsUser)) { $dsUser = $env:DB_USERNAME }
if ([string]::IsNullOrWhiteSpace($dsUser)) {
    Stop-Deploy -Summary '缺少数据库账号环境变量 DB_USERNAME（或 SPRING_DATASOURCE_USERNAME）。' -Advice '先设置环境变量再重跑，例如：$env:DB_USERNAME=''root''；$env:DB_PASSWORD=''你的口令''；$env:DB_URL=''jdbc:mysql://localhost:3306/blind_box_meal?...''。' -Code 2
}
$dsPass = $env:SPRING_DATASOURCE_PASSWORD
if ($null -eq $dsPass) { $dsPass = $env:DB_PASSWORD }
if ($null -eq $dsPass) { $dsPass = '' }

if ($spPort -ne $null -and $spPort -match '^\d+$') { $script:BackendPort = [int]$spPort }

$urlMatch = [regex]::Match($dsUrl, 'jdbc:mysql://(?<host>[^:/]+):(?<port>\d+)/(?<db>[A-Za-z0-9_\-]+)')
if (-not $urlMatch.Success) {
    Stop-Deploy -Summary ('解析 JDBC URL 失败：' + $dsUrl) -Advice '请确认 DB_URL 形如 jdbc:mysql://host:port/dbname?参数。' -Code 2
}
$ymlHost = $urlMatch.Groups['host'].Value
$ymlPort = [int]$urlMatch.Groups['port'].Value
$ymlDb = $urlMatch.Groups['db'].Value
$ymlUser = $dsUser
$ymlPass = $dsPass

Write-Info ('数据源（来自环境变量）：主机 ' + $ymlHost + ' 端口 ' + $ymlPort + ' 库 ' + $ymlDb + ' 用户 ' + $ymlUser + ' 密码 ***')
Write-Info ('后端端口：' + $script:BackendPort)
if (($ymlHost.ToLower() -ne 'localhost') -and ($ymlHost -ne '127.0.0.1')) {
    Write-Warn ('配置文件指向远程主机 ' + $ymlHost + '，本脚本按本机部署思路只探测 127.0.0.1，若远程库可用而本机无 MySQL 则会判定失败。')
}

$script:MySqlCli = Resolve-MySqlClient
if ($script:MySqlCli -eq $null) {
    Stop-Deploy -Summary '未找到 mysql 命令行客户端。' -Advice '请安装 MySQL（客户端工具会随 Server 一起安装），或把 mysql.exe 所在目录加入 PATH；也可用 -Path 手动确认安装位置。' -Code 2
}
Write-Info ('mysql 客户端：' + $script:MySqlCli)

$candidates = New-Object 'System.Collections.Generic.List[object]'
$c1 = New-Object psobject -Property @{ Port = $ymlPort; User = $ymlUser; Pass = $ymlPass; Label = '环境变量主库'; SelfContained = $false }
$candidates.Add($c1) | Out-Null
$selfPass = $env:DEV_MYSQL_ROOT_PASSWORD
if (($ymlPort -ne 3316) -and (-not [string]::IsNullOrWhiteSpace($selfPass))) {
    $c2 = New-Object psobject -Property @{ Port = 3316; User = 'root'; Pass = $selfPass; Label = '项目内自包含实例'; SelfContained = $true }
    $candidates.Add($c2) | Out-Null
    $c3 = New-Object psobject -Property @{ Port = 3316; User = $ymlUser; Pass = $ymlPass; Label = '3316（沿用环境变量账号）'; SelfContained = $true }
    $candidates.Add($c3) | Out-Null
}

$chosen = $null
foreach ($cand in $candidates) {
    if ($cand.Port -le 0) { continue }
    if ($cand.SelfContained) {
        $selfDir = Join-Path $Root '.mysql'
        if (-not (Test-Path -LiteralPath $selfDir)) {
            Write-Info ('候选 ' + $cand.Port + '（' + $cand.Label + '）：.mysql 数据目录不存在，跳过。')
            continue
        }
    }
    $script:DbUser = $cand.User
    $script:DbPass = $cand.Pass
    if (Test-MySqlReachable -Port $cand.Port -User $cand.User -Pass $cand.Pass -Label $cand.Label) {
        $chosen = $cand
        break
    }
}

if ($chosen -eq $null) {
    Stop-Deploy -Summary ('MySQL 连接失败：已尝试端口 ' + ($candidates | ForEach-Object { $_.Port } | Sort-Object -Unique | Out-String).Trim().Replace("`r`n", ' ') + '，均不可用。') -Advice '方案一：启动本机 MySQL 服务（services.msc 中启动 MySQL，确认 3306 监听）并核对环境变量 DB_URL/DB_USERNAME/DB_PASSWORD。方案二：先设置 DEV_MYSQL_ROOT_PASSWORD，再运行自包含实例 powershell -ExecutionPolicy Bypass -File scripts\dev-up.ps1（3316）。' -Code 2
}

$script:DbPort = $chosen.Port
$script:DbUser = $chosen.User
$script:DbPass = $chosen.Pass
$script:DbKind = $chosen.Label
$script:DbName = $ymlDb
$script:DbHost = '127.0.0.1'
if ($chosen.SelfContained) {
    Write-Ok ('使用项目内自包含 MySQL 实例（端口 3316，数据目录 .mysql），后端将通过环境变量指向该实例；如需后端读取配置文件请改 application.yml。')
} else {
    Write-Ok ('使用环境变量指定的 MySQL（端口 ' + $script:DbPort + '，密码 ***）')
}

$env:MYSQL_PWD = $script:DbPass
$existsRes = Invoke-MySqlQuery -Sql ('select count(*) from information_schema.tables where table_schema = ''' + $script:DbName + '''') -Db ''
$tableCount = -1
if ($existsRes.Code -eq 0 -and $existsRes.Lines.Count -gt 0) {
    [int]::TryParse($existsRes.Lines[0], [ref]$tableCount) | Out-Null
}
if ($tableCount -lt 0) {
    Stop-Deploy -Summary '无法查询 information_schema，数据库权限不足。' -Advice ('请确认账号 ' + $script:DbUser + ' 具备 information_schema 读权限。') -Code 2
}
Write-Info ('数据库 ' + $script:DbName + ' 现有表数量：' + $tableCount)

if ($Backup) {
    $script:Stage = '仅备份模式'
    $bf = Backup-Database -Tag 'manual'
    if ($null -eq $bf) {
        Stop-Deploy -Summary '备份模式结束：数据库备份没有成功，未做任何其它改动。' -Advice ('请确认 mysqldump.exe 可用、账号具备 SELECT/LOCK TABLES 权限；也可手动执行：mysqldump --single-transaction -h 127.0.0.1 -P ' + $script:DbPort + ' -u ' + $script:DbUser + ' ' + $script:DbName + ' > backup.sql') -Code 3
    }
    Write-Host ''
    Write-Host ('备份文件：' + $bf)
    Write-Host ('备份目录：' + $script:BackupDir + '（在项目之外，删项目也不会带走它）')
    exit 0
}

$script:Stage = '步骤 3/8 建库与导入'
Write-Step '步骤 3/8 建库与数据导入'

$needResetConfirm = $false
if ($Reset) {
    if ($DryRun) {
        Write-Info '试运行模式：跳过 /reset 的删除确认与 DROP DATABASE。'
    } else {
        $needResetConfirm = $true
    }
}
if ($needResetConfirm) {
    Write-Warn ('即将删除并重建数据库 ' + $script:DbName + '（端口 ' + $script:DbPort + '），其中所有业务数据会丢失，包括上传后写入数据库的菜品、订单记录。')
    $answer = Read-Host '如需继续请输入 yes，其他任意输入将取消重建'
    if ($answer -ne 'yes') {
        Write-Info '已取消重建，将按现有库继续部署。'
        $needResetConfirm = $false
    }
}
if ($needResetConfirm) {
    if ($script:DbName -notmatch '^[A-Za-z0-9_]+$') {
        Stop-Deploy -Summary '库名包含非预期字符，已拒绝执行 DROP。' -Advice '请手动检查 application.yml 中的库名。' -Code 3
    }
    $script:Stage = '步骤 3/8 重建库前备份'
    $preBak = Backup-Database -Tag 'pre-reset'
    if ($null -eq $preBak) {
        Stop-Deploy -Summary '已取消重建：DROP DATABASE 之前的备份未成功，本脚本不允许无备份删库。' -Advice '先跑 deploy.bat /backup 确认 mysqldump 可用，再重试 /reset。' -Code 3
    }
    Write-Info ('备份就绪，继续删除并重建 ' + $script:DbName)
    $dropRes = Invoke-MySqlQuery -Sql ('DROP DATABASE IF EXISTS ' + $script:DbName) -Db ''
    if ($dropRes.Code -ne 0) {
        Write-Fail ('DROP DATABASE 失败：' + $dropRes.Text)
        Stop-Deploy -Summary '重建库被中止。' -Advice '请检查账号权限（需要 DROP 权限），或手动在 MySQL 客户端执行后重跑。' -Code 3
    }
    Write-Ok ('已删除数据库 ' + $script:DbName)
    $tableCount = 0
}

$schemaPath = Join-Path $script:ResDir 'schema.sql'
$dataPath = Join-Path $script:ResDir 'data.sql'
$bulkPath = Join-Path $script:ResDir 'data_bulk.sql'

$shouldImport = $true
if ($SkipImport) {
    $shouldImport = $false
    Write-Info '收到 /skip-import，跳过建库与导入步骤。'
} elseif (($tableCount -gt 0) -and (-not $Reset)) {
    $probeDish = Get-TableCountSafe -Table 'dish'
    if ($probeDish -gt 0) {
        $shouldImport = $false
        Write-Ok ('数据库已初始化（表 ' + $tableCount + ' 张，菜品 ' + $probeDish + ' 条），跳过导入以避免主键冲突；如需重建请使用 /reset。')
    }
}

if ($shouldImport) {
    if ($DryRun) {
        Write-Info '试运行模式：不执行导入。计划依次导入 schema.sql、data.sql、data_bulk.sql（存在才导）。'
    } else {
        $importList = New-Object 'System.Collections.Generic.List[string]'
        if (Test-Path -LiteralPath $schemaPath) { $importList.Add($schemaPath) | Out-Null } else { Write-Warn ('缺少建库脚本：' + $schemaPath) }
        if (Test-Path -LiteralPath $dataPath) { $importList.Add($dataPath) | Out-Null } else { Write-Warn ('缺少演示数据脚本：' + $dataPath) }
        if (Test-Path -LiteralPath $bulkPath) {
            $importList.Add($bulkPath) | Out-Null
            Write-Info ('检测到批量菜品数据：' + $bulkPath)
        } else {
            Write-Info ('批量菜品数据尚未生成，跳过：server\src\main\resources\data_bulk.sql')
        }
        foreach ($f in $importList) {
            $fwd = $f.Replace('\', '/')
            Write-Info ('导入 ' + (Split-Path -Leaf $f) + ' ...')
            $r = Invoke-MySqlRaw -Arguments ('--default-character-set=utf8mb4 -e "source ' + $fwd + '"') -Port $script:DbPort
            if ($r.Code -ne 0) {
                Write-Fail ((('导入失败：' + $f) + "`n") + $r.Text)
                Stop-Deploy -Summary ('SQL 文件导入失败：' + (Split-Path -Leaf $f)) -Advice '请把上面 mysql 的错误输出对照 schema 检查：常见原因是表已存在但结构不同（可用 /reset 重建）、字符集不是 utf8mb4、或账号缺少 CREATE/INSERT 权限。' -Code 3
            }
            Write-Ok ((Split-Path -Leaf $f) + ' 导入完成')
        }
    }
}

$counts = @{}
foreach ($t in @('dish', 'shop', 'box_tier', 'user')) {
    if ($DryRun -and $tableCount -eq 0) {
        $counts[$t] = -1
        continue
    }
    $counts[$t] = Get-TableCountSafe -Table $t
}
foreach ($t in @('dish', 'shop', 'box_tier', 'user')) {
    $v = $counts[$t]
    if ($v -lt 0) {
        Write-Warn ('表 ' + $t + ' 计数不可用（表不存在或未导入）')
    } else {
        Write-Info ('表 ' + $t + ' 记录数：' + $v)
    }
}
if ($counts['dish'] -le 0) {
    Write-Warn '菜品数为 0，前端将无内容可展示。请确认 schema.sql/data.sql 是否成功导入（或去掉 /skip-import 重跑）。'
}

$script:Stage = '步骤 4/8 图片资源校验'
Write-Step '步骤 4/8 图片资源校验'
Invoke-ImageCheck
Write-Info '本脚本不会删除 server\uploads 下的任何文件。'

if ($DryRun) {
    Write-Host ''
    Write-Host '---- 试运行结束（未构建、未启动、未导入）----'
    Write-Info ('数据库：端口 ' + $script:DbPort + '（' + $script:DbKind + '），表 ' + $tableCount + ' 张')
    Write-Info ('后端端口 ' + $script:BackendPort + ' 状态：' + $(if (Test-PortListening -Port $script:BackendPort) { '已监听' } else { '未监听' }))
    Write-Info ('计划前端模式：' + $(if ($Dev) { 'npm run dev（开发服务器，含 /api 代理）' } else { 'vite preview（构建产物静态预览）' }))
    Add-LogLine '试运行结束'
    exit 0
}

$script:Stage = '步骤 5/8 前端构建'
Write-Step '步骤 5/8 前端依赖与构建'

$nmDir = Join-Path $script:WebDir 'node_modules'
if ($Dist) {
    $distIndexPre = Join-Path $script:WebDir 'dist\index.html'
    if (-not (Test-Path -LiteralPath $distIndexPre)) {
        Stop-Deploy -Summary '/dist 模式需要已经构建好的 web\dist，但产物不存在。' -Advice ('去掉 /dist 让脚本自己构建，或手动执行：cd /d "' + $script:WebDir + '" && npm run build') -Code 4
    }
    Write-Ok ('离线产物模式：直接使用 ' + $distIndexPre + '，不装依赖也不重新构建（目标机只需要 JDK 与 Node）。')
} elseif (-not (Test-Path -LiteralPath $nmDir)) {
    Write-Info '未检测到 web\node_modules，执行 npm install（可能需要几分钟）...'
    $rc = Invoke-NpmLive -WorkDir $script:WebDir -NpmArgs @('install', '--no-audit', '--no-fund')
    if ($rc -ne 0) {
        Stop-Deploy -Summary ('npm install 失败（退出码 ' + $rc + '）。') -Advice '请在 web 目录手动执行 npm install 查看报错；常见原因是 npm registry 不可达，可先执行 npm config set registry 换成可用镜像。' -Code 4
    }
    Write-Ok 'npm install 完成'
    Write-Info 'web\node_modules 已存在，跳过 npm install。'
}

if ($Dist) {
    Write-Info '离线产物模式已跳过 npm 相关步骤。'
} elseif ($Dev) {
    Write-Info '收到 /dev，跳过生产构建，使用 Vite 开发服务器。'
} else {
    $distIndex = Join-Path $script:WebDir 'dist\index.html'
    if (Test-Path -LiteralPath $distIndex) {
        Write-Info ('已存在构建产物：' + $distIndex + '，仍会重新构建以保证与源码一致。')
    }
    Write-Info '执行 npm run build ...'
    $rc = Invoke-NpmLive -WorkDir $script:WebDir -NpmArgs @('run', 'build')
    if (($rc -ne 0) -or (-not (Test-Path -LiteralPath $distIndex))) {
        Stop-Deploy -Summary ('前端构建失败（退出码 ' + $rc + '）。') -Advice '请在 web 目录执行 npm run build 查看具体报错；若只想快速验证功能，可改用 /dev 参数以开发服务器方式运行。' -Code 4
    }
    Write-Ok '前端构建完成，产物在 web\dist'
}

$script:Stage = '步骤 6/8 启动后端'
Write-Step '步骤 6/8 启动后端服务'

$backendPort = $script:BackendPort
$backendReused = $false
$backendStarted = $false
if (Test-PortListening -Port $backendPort) {
    if (Test-OurBackendOnPort -Port $backendPort) {
        $backendReused = $true
        Write-Ok ('后端端口 ' + $backendPort + ' 已有本项目服务在运行，复用不重启。')
    } else {
        $who = (Get-PortProcessInfo -Port $backendPort) -join ' ; '
        Stop-Deploy -Summary ('端口 ' + $backendPort + ' 被其他进程占用：' + $who) -Advice '请关闭占用该端口的程序（或在 server\src\main\resources\application.yml 中改 server.port 后重跑）。' -Code 5
    }
}

if (-not $backendReused) {
    $jarList = @()
    if (Test-Path -LiteralPath (Join-Path $script:ServerDir 'target')) {
        $jarList = @(Get-ChildItem -LiteralPath (Join-Path $script:ServerDir 'target') -Filter '*.jar' -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch '(sources|javadoc)\.jar$' } | Sort-Object LastWriteTime -Descending)
    }
    $runLines = @()
    if ($jarList.Count -gt 0) {
        $jarPath = $jarList[0].FullName
        Write-Info ('使用已打包的 jar 启动：' + $jarList[0].Name)
        $runLines = @('java -jar "' + $jarPath + '"')
    } else {
        Write-Info '未找到可运行的 jar，改用 mvnw.cmd spring-boot:run（首次会下载依赖，请耐心等待）。'
        $runLines = @('call mvnw.cmd spring-boot:run')
    }
    $jdbcUrl = 'jdbc:mysql://' + $ymlHost + ':' + $script:DbPort + '/' + $script:DbName + '?useUnicode=true&characterEncoding=utf8&serverTimezone=Asia/Shanghai&useSSL=false&allowPublicKeyRetrieval=true'
    Write-Info ('后端数据源环境变量：' + ('jdbc:mysql://' + $ymlHost + ':' + $script:DbPort + '/' + $script:DbName + ' 密码 ***'))
    $env:SPRING_DATASOURCE_URL = $jdbcUrl
    $env:SPRING_DATASOURCE_USERNAME = $script:DbUser
    $env:SPRING_DATASOURCE_PASSWORD = $script:DbPass
    $launcher = New-ServiceLauncher -FileName 'deploy-backend.cmd' -Title ('盲盒-后端 ' + $backendPort) -WorkDir $script:ServerDir -RunLines $runLines
    if (-not (Start-ServiceWindow -Launcher $launcher -WorkDir $script:ServerDir)) {
        Stop-Deploy -Summary '后端窗口启动失败。' -Advice ('请手动双击运行 ' + $launcher + ' 查看具体报错。') -Code 5
    }
    $backendStarted = $true
    Write-Info ('已打开独立窗口「盲盒-后端 ' + $backendPort + '」，该窗口即后端日志，请勿关闭。')
}

$script:Stage = '步骤 7/8 启动前端'
Write-Step '步骤 7/8 启动前端服务'

$candPorts = @(5173, 5174, 5175, 5176, 5177, 5178)
$frontendPort = 0
$frontendReused = $false

if (Test-Path -LiteralPath $script:PortFile) {
    $raw = (Get-Content -LiteralPath $script:PortFile -Raw)
    $digits = ($raw -replace '[^0-9]', '')
    if (($digits -ne '') -and ($digits -match '^\d+$')) {
        $p = [int]$digits
        if (Test-OurFrontendOnPort -Port $p) {
            $frontendPort = $p
            $frontendReused = $true
            Write-Ok ('复用已在运行的前端（端口 ' + $p + '，来自 .tmp2\frontend.port）。')
        }
    }
}
if ($frontendPort -eq 0) {
    foreach ($p in $candPorts) {
        if (Test-OurFrontendOnPort -Port $p) {
            $frontendPort = $p
            $frontendReused = $true
            Write-Ok ('检测到本项目前端已在端口 ' + $p + ' 运行，复用不重启。')
            break
        }
    }
}
if ($frontendPort -eq 0) {
    foreach ($p in $candPorts) {
        if (-not (Test-PortListening -Port $p)) {
            $frontendPort = $p
            break
        }
    }
}
if ($frontendPort -eq 0) {
    Stop-Deploy -Summary '5173-5178 端口均被占用，且都不是本项目前端。' -Advice '请关闭占用这些端口的程序后重跑，或手动指定空闲端口。' -Code 5
}

if (-not $frontendReused) {
    $feLines = @()
    $feWorkDir = $script:WebDir
    if ($Dist) {
        Write-Info ('以离线静态产物方式启动前端（node scripts\serve-dist.mjs，端口 ' + $frontendPort + '，自带 /api 与 /uploads 反代及 history 回退）...')
        $feLines = @('node "' + (Join-Path $script:ScriptsDir 'serve-dist.mjs') + '" --dist "' + (Join-Path $script:WebDir 'dist') + '" --port ' + $frontendPort + ' --api http://127.0.0.1:' + [string]$script:BackendPort)
        $feWorkDir = $script:Root
    } elseif ($Dev) {
        Write-Info ('以开发服务器方式启动前端（端口 ' + $frontendPort + '，含 /api 与 /uploads 代理）...')
        $feLines = @('call npm-dev.bat ' + $frontendPort)
    } else {
        Write-Info ('以静态预览方式启动前端（vite preview，端口 ' + $frontendPort + '）...')
        $feLines = @('call npm.cmd run preview -- --port ' + $frontendPort + ' --strictPort --host 127.0.0.1')
    }
    $feLauncher = New-ServiceLauncher -FileName 'deploy-frontend.cmd' -Title ('盲盒-前端 ' + $frontendPort) -WorkDir $feWorkDir -RunLines $feLines
    if (-not (Start-ServiceWindow -Launcher $feLauncher -WorkDir $feWorkDir)) {
        Stop-Deploy -Summary '前端窗口启动失败。' -Advice ('请手动双击运行 ' + $feLauncher + ' 查看报错。') -Code 5
    }
    Write-AsciiFile -Path $script:PortFile -Content ($frontendPort.ToString() + "`n")
    Write-Info ('已打开独立窗口「盲盒-前端 ' + $frontendPort + '」。')
} else {
    Write-AsciiFile -Path $script:PortFile -Content ($frontendPort.ToString() + "`n")
}

$script:Stage = '步骤 8/8 健康检查'
Write-Step '步骤 8/8 健康检查（最长 180 秒）'

$deadline = (Get-Date).AddSeconds(180)
$backendReady = $false
$apiOk = $false

while ((Get-Date) -lt $deadline) {
    if (Test-PortListening -Port $backendPort) {
        $backendReady = $true
        break
    }
    if (-not $backendStarted) {
        break
    }
    Start-Sleep -Seconds 2
}

if (-not $backendReady) {
    if ($backendReused) {
        Stop-Deploy -Summary ('端口 ' + $backendPort + ' 未监听，但此前判定可复用，说明服务刚好退出。') -Advice '请重新运行本脚本；并查看「盲盒-后端」窗口确认 Spring Boot 启动报错原因。' -Code 6
    }
    Stop-Deploy -Summary ('后端在 180 秒内未监听端口 ' + $backendPort + '。') -Advice ('请查看窗口「盲盒-后端 ' + $backendPort + '」的日志：若提示数据库连接失败请核对端口 ' + $script:DbPort + ' 与账号；若仍在下载 Maven 依赖请等待完成后重跑本脚本。') -Code 6
}

Write-Info ('后端端口 ' + $backendPort + ' 已监听，等待应用初始化完成...')
$initWait = 2
if ($backendStarted) { $initWait = 5 }
Start-Sleep -Seconds $initWait

$attempts = 1
if ($backendStarted) { $attempts = 3 }
$apiOk = Test-BackendApiOk -MaxAttempts $attempts -GapSeconds 6
if ($apiOk) {
    Write-Ok '后端真正可用：POST /api/auth/login 返回 HTTP 200 且 code=0'
} else {
    Write-Fail ('登录校验未通过：' + $script:LastApiNote)
    Stop-Deploy -Summary '后端端口已就绪，但业务接口未通过校验。' -Advice ('请用浏览器访问 http://localhost:' + $backendPort + '/api/auth/login 复现；若响应 code=1 且提示账号不存在，说明演示数据未导入，请去掉 /skip-import 或使用 /reset 重跑；若为 404 请确认 server.port 与上下文路径配置。') -Code 6
}

$frontendReady = $false
$feDeadline = (Get-Date).AddSeconds(60)
while ((Get-Date) -lt $feDeadline) {
    if (Test-FrontendPageOk -Port $frontendPort) {
        $frontendReady = $true
        break
    }
    Start-Sleep -Seconds 2
}
if (-not $frontendReady) {
    Stop-Deploy -Summary ('前端未能在 60 秒内返回含 <title> 的页面（端口 ' + $frontendPort + '）。') -Advice ('请查看窗口「盲盒-前端 ' + $frontendPort + '」日志；若提示端口被占用，可关闭旧窗口后重跑；构建产物模式请确认 web\dist 已生成。') -Code 6
}
Write-Ok ('前端页面可访问：http://localhost:' + $frontendPort)

$proxyState = Get-FrontendApiProxyState -Port $frontendPort
if ($proxyState -eq 'ok') {
    Write-Info '前端 /api 转发正常（未登录访问 /api/shops 返回后端 401，符合预期）。'
} elseif ($proxyState -eq 'noprefix') {
    Write-Warn '前端 /api 请求被本地页面拦截（返回的是 HTML），说明当前静态预览模式没有接口代理。'
    Write-Warn '如需完整功能，请使用 /dev 参数以开发服务器方式部署（开发服务器自带 /api 与 /uploads 代理）。'
} else {
    Write-Info '未能确定前端接口代理状态，请在浏览器中登录验证。'
}

Write-Host ''
Write-Host '============================================================'
Write-Host '                部署完成 · 摘要'
Write-Host '============================================================'
$summary = New-Object 'System.Collections.Generic.List[string]'
$summary.Add('数据库地址      ：127.0.0.1:' + $script:DbPort + '（' + $script:DbKind + '，用户 ' + $script:DbUser + '，密码 ***）')
$summary.Add('数据表数量      ：' + $tableCount)
$summary.Add('菜品 dish       ：' + $counts['dish'] + ' 条')
$summary.Add('店铺 shop       ：' + $counts['shop'] + ' 条')
$summary.Add('盲盒档位 box_tier：' + $counts['box_tier'] + ' 条')
$summary.Add('用户 user       ：' + $counts['user'] + ' 条')
$summary.Add('菜品图片        ：实际 ' + $script:ImgActualCount + ' 张，清单期望 ' + $script:ImgExpectedCount + ' 张，缺 ' + $script:ImgMissingCount + ' 张')
$summary.Add('后端地址        ：http://localhost:' + $backendPort + $(if ($backendReused) { '（复用已有服务）' } else { '（本次启动）' }))
$summary.Add('前端地址        ：http://localhost:' + $frontendPort + $(if ($Dist) { '（离线产物直供）' } elseif ($Dev) { '（开发服务器）' } else { '（构建产物预览）' }) + $(if ($frontendReused) { '（复用已有服务）' } else { '（本次启动）' }))
$summary.Add('演示账号        ：见 README「演示账号」说明（口令在 data.sql 演示数据中，仅本地演示，上线前必须修改）')
$summary.Add('日志文件        ：' + $script:LogFile)
foreach ($s in $summary) {
    Write-Host $s
    Add-LogLine $s
}
if ($counts['dish'] -le 0) {
    Write-Warn '注意：菜品数为 0，请先导入数据（去掉 /skip-import，或使用 /reset 重建）。'
}
if ($script:ImgMissingCount -gt 0) {
    Write-Warn ('注意：仍有 ' + $script:ImgMissingCount + ' 张菜品图缺失，可稍后用 /fetch-images 补齐。')
}
Write-Host ''
Write-Host '提示：关闭「盲盒-后端」「盲盒-前端」窗口即可停止对应服务；再次运行本脚本会自动复用。'

Add-LogLine '部署成功完成'

if ($NoBrowser) {
    Write-Info '已按 /nobrowser 跳过打开浏览器。'
} else {
    try {
        Start-Process ('http://localhost:' + $frontendPort)
        Write-Info ('已打开浏览器：http://localhost:' + $frontendPort)
    } catch {
        Write-Warn ('自动打开浏览器失败，请手动访问 http://localhost:' + $frontendPort)
    }
}
exit 0
