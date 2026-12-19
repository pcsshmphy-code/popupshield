<#
    광고팝업차단기 (PopupShield) v1.1
    Windows에서 광고·이상한 웹사이트가 저절로 뜨는 원인을 찾아 치료하고, 다시 생기지 않도록 막는 도구.
    v1.1: 알려진 광고 프로그램 DB·일괄 제거, 브라우저 방문 기록의 광고 창 흔적 분석,
          광고 중계 주소 차단(크롬 정책 + hosts), 실시간 감시의 광고 창 열림 감지

    사용법 (보통은 '실행.bat'을 더블클릭하면 됨)
      powershell -ExecutionPolicy Bypass -File PopupShield.ps1                 # 메뉴
      powershell -ExecutionPolicy Bypass -File PopupShield.ps1 -Mode Scan      # 검사만
      powershell -ExecutionPolicy Bypass -File PopupShield.ps1 -Mode All -Auto # 원클릭 치료+보호+감시
    모드: Menu, Scan, Clean, Protect, Unprotect, Restore, Monitor, InstallGuard, RemoveGuard, Status, All
#>
[CmdletBinding()]
param(
    [ValidateSet('Menu','Scan','Clean','Protect','Unprotect','Restore','Monitor','InstallGuard','RemoveGuard','Status','All')]
    [string]$Mode = 'Menu',
    [switch]$Auto,                    # 확인 없이 '권장' 조치만 자동 적용
    [switch]$NoOpen,                  # HTML 보고서를 자동으로 열지 않음
    [switch]$SafeDns,                 # 보호 시 브라우저에 광고차단 DNS(DoH) 적용
    [string[]]$ExtraShortcutPath,     # 추가로 검사할 바로가기 폴더
    [string]$RestoreId,               # 되돌릴 치료 기록 ID
    [string]$DataRoot,
    [string]$JsonOut,                 # (앱 연동) 검사·치료 결과를 이 경로에 JSON으로 저장
    [string[]]$FixKey,                # (앱 연동) Clean 모드에서 이 Key의 항목만 묻지 않고 치료
    [string]$FixKeyFile               # (앱 연동) 위 Key 목록을 한 줄에 하나씩 적은 UTF-8 파일
)
if ($FixKeyFile -and (Test-Path -LiteralPath $FixKeyFile)) {
    $FixKey = @(Get-Content -LiteralPath $FixKeyFile -Encoding UTF8 | Where-Object { $_.Trim() })
}

Set-StrictMode -Off
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

# ───────────────────────────── 기본 설정 ─────────────────────────────
$Script:Version     = '1.1.0'
$Script:AppName     = '광고팝업차단기 (PopupShield)'
$Script:ScriptPath  = $PSCommandPath
$Script:ToolDir     = $PSScriptRoot
if (-not $DataRoot) { $DataRoot = Join-Path $env:LOCALAPPDATA 'PopupShield' }
$Script:DataRoot      = $DataRoot
$Script:ReportDir     = Join-Path $DataRoot 'Reports'
$Script:QuarantineDir = Join-Path $DataRoot 'Quarantine'
$Script:LogDir        = Join-Path $DataRoot 'Logs'
$Script:StateFile     = Join-Path $DataRoot 'protect_state.json'
$Script:GuardDir      = Join-Path $env:LOCALAPPDATA 'PopupShield'
$Script:GuardTaskName = 'PopupShield Guard'
$Script:GuardRunName  = 'PopupShield Guard'
$Script:DohTemplate   = 'https://dns.adguard-dns.com/dns-query'
$Script:AutoMode      = [bool]$Auto
foreach ($d in @($Script:DataRoot, $Script:ReportDir, $Script:QuarantineDir, $Script:LogDir)) {
    if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
}

$Script:SevRank  = @{ High = 3; Medium = 2; Low = 1; Info = 0 }
$Script:SevLabel = @{ High = '위험'; Medium = '주의'; Low = '낮음'; Info = '정보' }
$Script:SevColor = @{ High = 'Red'; Medium = 'Yellow'; Low = 'Cyan'; Info = 'Gray' }

$Script:BrowserExeRegex = '(?i)(chrome|msedge|whale|firefox|iexplore|brave|opera|vivaldi)\.exe'
$Script:UrlRegex        = '(?i)\b(?:https?://|www\.)[^\s"''<>|]+'

$Script:Browsers = @(
    @{ Name = 'Chrome';  Label = '크롬';     Exe = 'chrome.exe';  Kind = 'Chromium'; UserData = (Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data');                Policy = 'Software\Policies\Google\Chrome';        ExtReg = 'Google\Chrome\Extensions' },
    @{ Name = 'Edge';    Label = '엣지';     Exe = 'msedge.exe';  Kind = 'Chromium'; UserData = (Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\User Data');              Policy = 'Software\Policies\Microsoft\Edge';       ExtReg = 'Microsoft\Edge\Extensions' },
    @{ Name = 'Whale';   Label = '웨일';     Exe = 'whale.exe';   Kind = 'Chromium'; UserData = (Join-Path $env:LOCALAPPDATA 'Naver\Naver Whale\User Data');           Policy = 'Software\Policies\Naver\Whale';          ExtReg = 'Naver\Whale\Extensions' },
    @{ Name = 'Brave';   Label = '브레이브'; Exe = 'brave.exe';   Kind = 'Chromium'; UserData = (Join-Path $env:LOCALAPPDATA 'BraveSoftware\Brave-Browser\User Data'); Policy = 'Software\Policies\BraveSoftware\Brave';  ExtReg = 'BraveSoftware\Brave\Extensions' },
    @{ Name = 'Firefox'; Label = '파이어폭스'; Exe = 'firefox.exe'; Kind = 'Firefox'; UserData = (Join-Path $env:APPDATA 'Mozilla\Firefox\Profiles');                Policy = 'Software\Policies\Mozilla\Firefox';      ExtReg = '' }
)

# 검색엔진·시작페이지로 정상적인 주소
$Script:KnownGoodHosts = @(
    'google.com','google.co.kr','naver.com','daum.net','kakao.com','bing.com','msn.com','microsoft.com','live.com',
    'office.com','duckduckgo.com','yahoo.com','yahoo.co.jp','ecosia.org','youtube.com','nate.com','zum.com',
    'startpage.com','brave.com','mozilla.org','firefox.com','whale.naver.com','gmail.com','outlook.com','github.com',
    'seowon.ac.kr','ac.kr','go.kr','or.kr','apple.com','chatgpt.com','claude.ai','notion.so'
)

# 광고 창이 열릴 때 거쳐 가는 중계 주소(광고 네트워크 클릭 중계·광고 프로그램 서버).
# '보호 켜기'에서 크롬 계열 URL 차단 정책과 hosts 파일로 막는다. block_domains.txt로 추가 가능.
$Script:AdRedirectDomains = @(
    'mediacategory.com',     # 모비온(Mobon) 광고 클릭 중계(servlet/drc, icoDrc)
    'searchforad.net',       # 광고 프로그램이 여는 중계 페이지(ic.php, icv.php)
    'webmastertool.co',      # 〃 (copen.php, cpage.php, cgo.php)
    'chatgot.co.kr',         # 〃 (/ad/cpc_open.php, icover_page.php)
    'chatopenai.co.kr',
    'searchconsole.co.kr',
    'searchcategory.co.kr',
    'weaping.co.kr'          # Temperature Indicator가 크롬 팝업 허용 정책에 심던 주소
)
# 광고 프로그램이 '보고 있는 사이트에 맞춰' 광고 탭을 열 때 쓰는 주소 형태(도메인이 바뀌어도 잡힘)
$Script:AdProgramUrlRegex = '(?i)https?://([a-z0-9.\-]+)/ad/(?:cpc_open|cpc_page|cpc_ajax|tab_open|icover_page|social_page)\.php\?[\x21-\x7e]{0,300}'

# 알려진 광고 프로그램. Rx는 설치 목록(이름|제조사), 시작 항목(이름|명령), 예약 작업(이름|명령)에 맞춰 본다.
# Folders는 설치 폴더 후보(폴더 경로도 Rx에 맞아야 격리 대상이 됨 — 엉뚱한 폴더를 옮기지 않기 위한 안전장치).
$Script:KnownAdware = @(
    @{ Name = 'Temperature Indicator (weaping)'
       Rx = '(?i)(TemperatureIndicator|Temperature Indicator|weaping|weapUpdater|GOODMAKERS)'
       Folders = @('%LOCALAPPDATA%\TemperatureIndicator')
       Why = '온도 표시 프로그램처럼 보이지만 브라우저 방문 기록을 읽는 기능(BrowserHistoryScanner)이 들어 있고, 크롬에 weaping.co.kr 팝업 강제 허용 정책을 심습니다. 무료 프로그램 설치 때 끼워 설치됩니다.' },
    @{ Name = 'WeDrop / Wedrop Find'
       Rx = '(?i)(WeDrop|Wedrop Find|Social Friends)'
       Folders = @('%APPDATA%\WeDrop')
       Why = '무료 프로그램(곰플레이어 등) 설치 때 끼워 설치됩니다. 브라우저 화면을 읽는 UI 자동화 구성요소가 들어 있으며, 보고 있는 사이트에 맞춘 광고 탭을 여는 광고 프로그램과 함께 발견됩니다.' },
    @{ Name = 'iGuard (Adon)'
       Rx = '(?i)(\\iGuard\\|iGuardUd|iGuardEx|^iGuard\b|Adon Co|Adon Corp)'
       Folders = @('%APPDATA%\iGuard')
       Why = '광고 회사(Adon)가 서명·배포하는 프로그램으로, 사용자 폴더에 설치되어 예약 작업으로 자동 실행됩니다.' }
)

# ───────────────────────────── 공통 도구 ─────────────────────────────
function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Write-Line([string]$Text, [string]$Color = 'White') { Write-Host $Text -ForegroundColor $Color }
function Write-Step([string]$Text) { Write-Host "  ▶ $Text" -ForegroundColor Cyan }

function Write-Log([string]$Text, [string]$Level = '정보') {
    $file = Join-Path $Script:LogDir ("popupshield_{0}.log" -f (Get-Date -Format 'yyyyMM'))
    $line = "{0} [{1}] {2}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Text
    try { Add-Content -LiteralPath $file -Value $line -Encoding UTF8 } catch {}
}

function Get-AllowList {
    $list = @()
    foreach ($f in @((Join-Path $Script:ToolDir 'allowlist.txt'), (Join-Path $Script:DataRoot 'allowlist.txt'))) {
        if (Test-Path -LiteralPath $f) {
            $list += Get-Content -LiteralPath $f -Encoding UTF8 | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('#') }
        }
    }
    return @($list | Select-Object -Unique)
}
$Script:AllowList = Get-AllowList

function Get-NotifyAllowList {
    $list = @()
    foreach ($f in @((Join-Path $Script:ToolDir 'notify_allow.txt'), (Join-Path $Script:DataRoot 'notify_allow.txt'))) {
        if (Test-Path -LiteralPath $f) {
            $list += Get-Content -LiteralPath $f -Encoding UTF8 | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('#') }
        }
    }
    return @($list | Select-Object -Unique)
}

# 차단할 광고 중계 주소 = 기본 목록 + block_domains.txt (allowlist.txt에 있는 주소는 제외)
function Get-BlockDomains {
    $list = @($Script:AdRedirectDomains)
    foreach ($f in @((Join-Path $Script:ToolDir 'block_domains.txt'), (Join-Path $Script:DataRoot 'block_domains.txt'))) {
        if (Test-Path -LiteralPath $f) {
            $list += Get-Content -LiteralPath $f -Encoding UTF8 | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('#') }
        }
    }
    $res = @()
    foreach ($x in $list) {
        $h = ([string]$x -replace '^(?i)[a-z][a-z0-9+.\-]*://', '' -replace '^\*\.', '').Split('/')[0].Trim().ToLowerInvariant()
        if ($h -match '^www\.') { $h = $h.Substring(4) }
        if ($h -match '^[a-z0-9\-]+(\.[a-z0-9\-]+)+$' -and -not (Test-Allowed $h)) { $res += $h }
    }
    return @($res | Select-Object -Unique)
}

function Test-Allowed([string]$Text) {
    if (-not $Text) { return $false }
    foreach ($a in $Script:AllowList) { if ($Text.IndexOf($a, [StringComparison]::OrdinalIgnoreCase) -ge 0) { return $true } }
    return $false
}

function Get-UrlHost([string]$Url) {
    if (-not $Url) { return '' }
    $s = $Url.Trim().Trim('"', "'")
    try { $s = [uri]::UnescapeDataString($s) } catch {}
    $s = ($s -split ',')[0]
    $s = $s -replace '^(?i)[a-z][a-z0-9+.\-]*://', ''
    $s = $s -replace '^\[\*\.\]', ''
    $s = $s.TrimStart('*', '.')
    $s = ($s -split '[/:?#\\]')[0]
    return $s.ToLowerInvariant()
}

function Test-KnownGoodHost([string]$HostName) {
    if (-not $HostName) { return $true }
    if ($HostName -match '^(localhost|127\.|\d+\.\d+\.\d+\.\d+$)') { return $true }
    foreach ($d in $Script:KnownGoodHosts) {
        if ($HostName -eq $d -or $HostName.EndsWith(".$d")) { return $true }
    }
    return (Test-Allowed $HostName)
}

# 알림 스팸·광고 사이트에서 흔한 주소 형태
function Test-SpamHost([string]$HostName) {
    if (-not $HostName) { return $false }
    if ($HostName -match '(?i)\.(xyz|top|site|online|click|live|icu|buzz|monster|rest|cfd|sbs|quest|bond|cyou|space|fun|club|life|today|win|loan|bid|stream|download|racing|review|work|ru|cn|tk|ml|ga|cf|gq)$') { return $true }
    if ($HostName -match '(?i)(push|notif|captcha|robot|allow|verify|clickadu|adsterra|propeller|popads|popcash|onclick|adcash|hilltop|monetag|galaksion|richads|pushground|evadav|news-?\d|\d{4,})') { return $true }
    return $false
}

function Get-MaxSeverity([string]$A, [string]$B) {
    if ($Script:SevRank[$B] -gt $Script:SevRank[$A]) { return $B } else { return $A }
}

function New-Finding {
    param(
        [string]$Category, [string]$Severity, [string]$Title, [string]$Detail, [string]$Location,
        [string]$FixType, [hashtable]$FixData, [string]$FixLabel, [switch]$NeedsAdmin, [switch]$Recommended, [string]$Advice
    )
    [pscustomobject]@{
        Key = "$Category|$Location|$Title"; Category = $Category; Severity = $Severity; Title = $Title; Detail = $Detail
        Location = $Location; FixType = $FixType; FixData = $FixData; FixLabel = $FixLabel
        NeedsAdmin = [bool]$NeedsAdmin; Recommended = [bool]$Recommended; Advice = $Advice; Result = $null
    }
}

Add-Type -AssemblyName System.Web.Extensions
function Read-JsonFile([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    try {
        $fs = New-Object IO.FileStream($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]'ReadWrite, Delete')
        $sr = New-Object IO.StreamReader($fs, [Text.Encoding]::UTF8, $true)
        $raw = $sr.ReadToEnd(); $sr.Close(); $fs.Close()
        $raw = $raw.TrimStart([char]0xFEFF)
        $ser = New-Object System.Web.Script.Serialization.JavaScriptSerializer
        $ser.MaxJsonLength = [int]::MaxValue
        $ser.RecursionLimit = 1000
        return $ser.DeserializeObject($raw)
    } catch { return $null }
}

function Get-JsonPath($Obj, [string[]]$Keys) {
    $cur = $Obj
    foreach ($k in $Keys) {
        if ($cur -is [System.Collections.IDictionary] -and $cur.ContainsKey($k)) { $cur = $cur[$k] } else { return $null }
    }
    return $cur
}

$Script:Wsh = New-Object -ComObject WScript.Shell
function Read-Shortcut([string]$Path) {
    try {
        $s = $Script:Wsh.CreateShortcut($Path)
        return [pscustomobject]@{ Target = [string]$s.TargetPath; Args = [string]$s.Arguments }
    } catch { return $null }
}

function Remove-UrlArgs([string]$ArgText) {
    $r = $ArgText -replace '(?i)"(?:https?://|www\.)[^"]*"', ''
    $r = $r -replace '(?i)(?:https?://|www\.)\S+', ''
    $r = $r -replace '(?i)--load-extension(=("[^"]*"|\S+))?', ''
    return ($r -replace '\s{2,}', ' ').Trim()
}

# 명령줄이 광고·악성 동작을 하는지 판단
function Get-CommandThreat([string]$Command) {
    if ([string]::IsNullOrWhiteSpace($Command)) { return $null }
    if ($Command -match '(?i)PopupShield') { return $null }
    $c = [Environment]::ExpandEnvironmentVariables($Command)
    $reasons = New-Object System.Collections.Generic.List[string]
    $sev = 'Info'

    $urls = @([regex]::Matches($c, $Script:UrlRegex) | ForEach-Object { $_.Value })
    $badUrls = @($urls | Where-Object { -not (Test-Allowed (Get-UrlHost $_)) })
    if ($badUrls.Count -gt 0) {
        if ($c -match $Script:BrowserExeRegex -or $c -match '(?i)(\bstart\b|explorer(\.exe)?\s|url\.dll|FileProtocolHandler|\bcmd(\.exe)?\b|microsoft-edge:)') {
            $reasons.Add('웹사이트(URL)를 자동으로 여는 명령'); $sev = Get-MaxSeverity $sev 'High'
        } else {
            $reasons.Add('명령에 웹 주소가 들어 있음'); $sev = Get-MaxSeverity $sev 'Medium'
        }
    }
    if ($c -match '(?i)\bmshta(\.exe)?\b') { $reasons.Add('mshta(HTML 앱) 실행 — 광고·악성코드가 자주 쓰는 방식'); $sev = Get-MaxSeverity $sev 'High' }
    if ($c -match '(?i)(javascript|vbscript):') { $reasons.Add('스크립트 주소(javascript:/vbscript:) 실행'); $sev = Get-MaxSeverity $sev 'High' }
    if ($c -match '(?i)\b[wc]script(\.exe)?\b') {
        if ($c -match '(?i)\\(AppData|Temp|ProgramData|Users\\Public)\\') { $reasons.Add('사용자 폴더의 스크립트(vbs/js) 실행'); $sev = Get-MaxSeverity $sev 'High' }
        else { $reasons.Add('Windows 스크립트 호스트(wscript/cscript) 실행'); $sev = Get-MaxSeverity $sev 'Medium' }
    }
    if ($c -match '(?i)(powershell|pwsh)' -and $c -match '(?i)\s-e(nc|ncodedcommand)?\s+[A-Za-z0-9+/=]{20,}') { $reasons.Add('암호화된 PowerShell 명령'); $sev = Get-MaxSeverity $sev 'High' }
    if ($c -match '(?i)(downloadstring|downloadfile|invoke-webrequest|\biwr\b|net\.webclient|bitsadmin|certutil.+-urlcache|invoke-expression|\biex\b)') { $reasons.Add('인터넷에서 코드를 받아 실행'); $sev = Get-MaxSeverity $sev 'High' }
    if ($c -match '(?i)--load-extension') { $reasons.Add('브라우저에 확장 프로그램을 강제로 끼워 넣음'); $sev = Get-MaxSeverity $sev 'High' }
    if ($c -match '(?i)\\(AppData\\Local\\Temp|Windows\\Temp)\\' -and $c -match '(?i)\.(exe|scr|com)\b') { $reasons.Add('임시 폴더의 프로그램 실행'); $sev = Get-MaxSeverity $sev 'Medium' }
    if ($c -match '(?i)rundll32(\.exe)?\s+"?[^,]*\\(AppData|Temp|Users\\Public)\\') { $reasons.Add('사용자 폴더의 DLL 실행'); $sev = Get-MaxSeverity $sev 'Medium' }

    if ($reasons.Count -eq 0) { return $null }
    return [pscustomobject]@{ Severity = $sev; Reasons = @($reasons); Urls = $urls }
}

function Get-InstalledBrowsers {
    $list = @()
    foreach ($b in $Script:Browsers) {
        $installed = Test-Path -LiteralPath $b.UserData
        if (-not $installed) {
            foreach ($h in @('HKEY_LOCAL_MACHINE', 'HKEY_CURRENT_USER')) {
                if (Test-Path -LiteralPath "Registry::$h\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\$($b.Exe)") { $installed = $true }
            }
        }
        if ($installed) { $list += $b }
    }
    return $list
}

# ───────────────────────────── 검사 모듈 ─────────────────────────────
function Find-TaskThreats {
    $out = @()
    try { $tasks = @(Get-ScheduledTask -ErrorAction Stop) } catch { return $out }
    foreach ($t in $tasks) {
        if ($t.TaskName -eq $Script:GuardTaskName) { continue }
        foreach ($a in @($t.Actions)) {
            if (-not $a -or $a.CimClass.CimClassName -ne 'MSFT_TaskExecAction') { continue }
            $cmd = ('{0} {1}' -f $a.Execute, $a.Arguments).Trim()
            $th = Get-CommandThreat $cmd
            if (-not $th) { continue }
            $rep = ''
            foreach ($tr in @($t.Triggers)) { if ($tr -and $tr.Repetition -and $tr.Repetition.Interval) { $rep = " / 반복 간격 $($tr.Repetition.Interval)" } }
            $full = "$($t.TaskPath)$($t.TaskName)"
            $out += New-Finding -Category '예약 작업' -Severity $th.Severity `
                -Title "예약 작업이 의심스러운 명령을 실행함: $full" `
                -Detail ("{0}{1} / 상태: {2}`n명령: {3}" -f ($th.Reasons -join ', '), $rep, $t.State, $cmd) `
                -Location $full -FixType 'RemoveTask' -FixData @{ TaskName = $t.TaskName; TaskPath = $t.TaskPath } `
                -FixLabel '예약 작업 백업 후 삭제' -Recommended:($th.Severity -eq 'High')
        }
    }
    return $out
}

function Find-RunKeyThreats {
    $out = @()
    $keys = @(
        'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run',
        'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\RunOnce',
        'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer\Run',
        'HKEY_LOCAL_MACHINE\Software\Microsoft\Windows\CurrentVersion\Run',
        'HKEY_LOCAL_MACHINE\Software\Microsoft\Windows\CurrentVersion\RunOnce',
        'HKEY_LOCAL_MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer\Run',
        'HKEY_LOCAL_MACHINE\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run',
        'HKEY_LOCAL_MACHINE\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\RunOnce'
    )
    foreach ($k in $keys) {
        $p = "Registry::$k"
        if (-not (Test-Path -LiteralPath $p)) { continue }
        $item = Get-Item -LiteralPath $p
        foreach ($n in $item.GetValueNames()) {
            if (-not $n -or $n -eq $Script:GuardRunName) { continue }
            $v = [string]$item.GetValue($n)
            $th = Get-CommandThreat $v
            if (-not $th) { continue }
            $out += New-Finding -Category '시작 프로그램(레지스트리)' -Severity $th.Severity `
                -Title "컴퓨터를 켤 때마다 실행되는 의심 항목: $n" `
                -Detail ("{0}`n명령: {1}" -f ($th.Reasons -join ', '), $v) -Location "$k\$n" `
                -FixType 'RemoveRegValue' -FixData @{ Key = $k; Name = $n } -FixLabel '레지스트리 백업 후 시작 항목 삭제' `
                -NeedsAdmin:($k -like 'HKEY_LOCAL_MACHINE*') -Recommended:($th.Severity -eq 'High')
        }
    }

    # Winlogon 하이재킹
    $wl = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
    try {
        $w = Get-Item -LiteralPath "Registry::$wl"
        $ui = [string]$w.GetValue('Userinit'); $sh = [string]$w.GetValue('Shell')
        if ($ui -and $ui -notmatch '^(?i)\s*C:\\Windows\\system32\\userinit\.exe\s*,?\s*$') {
            $out += New-Finding -Category '시작 프로그램(레지스트리)' -Severity 'High' -Title 'Windows 로그온 과정(Userinit)이 변조됨' `
                -Detail "현재 값: $ui" -Location "$wl\Userinit" -FixType 'SetRegValue' `
                -FixData @{ Key = $wl; Name = 'Userinit'; Value = 'C:\Windows\system32\userinit.exe,'; Kind = 'String' } `
                -FixLabel '기본값으로 복구' -NeedsAdmin -Recommended
        }
        if ($sh -and $sh -notmatch '^(?i)\s*explorer\.exe\s*$') {
            $out += New-Finding -Category '시작 프로그램(레지스트리)' -Severity 'High' -Title 'Windows 셸(Shell) 값이 변조됨' `
                -Detail "현재 값: $sh" -Location "$wl\Shell" -FixType 'SetRegValue' `
                -FixData @{ Key = $wl; Name = 'Shell'; Value = 'explorer.exe'; Kind = 'String' } -FixLabel '기본값으로 복구' -NeedsAdmin -Recommended
        }
    } catch {}
    $wlu = 'HKEY_CURRENT_USER\Software\Microsoft\Windows NT\CurrentVersion\Winlogon'
    try {
        $wu = Get-Item -LiteralPath "Registry::$wlu" -ErrorAction Stop
        if ($wu.GetValueNames() -contains 'Shell') {
            $out += New-Finding -Category '시작 프로그램(레지스트리)' -Severity 'High' -Title '사용자 Winlogon Shell 값이 추가됨(악성코드 흔적)' `
                -Detail ("현재 값: {0}" -f $wu.GetValue('Shell')) -Location "$wlu\Shell" -FixType 'RemoveRegValue' `
                -FixData @{ Key = $wlu; Name = 'Shell' } -FixLabel '백업 후 삭제' -Recommended
        }
    } catch {}
    return $out
}

function Find-StartupFolderThreats {
    $out = @()
    $folders = @(
        @{ Path = [Environment]::GetFolderPath('Startup'); Admin = $false },
        @{ Path = [Environment]::GetFolderPath('CommonStartup'); Admin = $true }
    )
    foreach ($f in $folders) {
        if (-not $f.Path -or -not (Test-Path -LiteralPath $f.Path)) { continue }
        foreach ($file in Get-ChildItem -LiteralPath $f.Path -File -Force -ErrorAction SilentlyContinue) {
            if ($file.Name -ieq 'desktop.ini' -or $file.Name -match '(?i)PopupShield') { continue }
            $sev = $null; $why = ''; $ext = $file.Extension.ToLowerInvariant()
            switch -Regex ($ext) {
                '^\.lnk$' {
                    $sc = Read-Shortcut $file.FullName
                    if ($sc) {
                        $th = Get-CommandThreat ("{0} {1}" -f $sc.Target, $sc.Args)
                        if ($th) { $sev = $th.Severity; $why = ($th.Reasons -join ', ') + "`n대상: $($sc.Target) $($sc.Args)" }
                    }
                }
                '^\.url$' {
                    $u = (Get-Content -LiteralPath $file.FullName -ErrorAction SilentlyContinue | Where-Object { $_ -match '^URL=' } | Select-Object -First 1) -replace '^URL=', ''
                    if ($u -and -not (Test-Allowed (Get-UrlHost $u))) { $sev = 'High'; $why = "컴퓨터를 켤 때마다 웹사이트를 엶: $u" }
                }
                '^\.(vbs|vbe|js|jse|wsf|hta)$' {
                    $sev = 'Medium'; $why = '시작 폴더에 스크립트 파일이 있음'
                    $txt = ''; try { $txt = [IO.File]::ReadAllText($file.FullName) } catch {}
                    if ($txt.Length -gt 65536) { $txt = $txt.Substring(0, 65536) }
                    $th = Get-CommandThreat $txt
                    if ($th -or $ext -eq '.hta') { $sev = 'High'; if ($th) { $why += ' / ' + ($th.Reasons -join ', ') } }
                }
                '^\.(bat|cmd|ps1)$' {
                    $txt = ''; try { $txt = [IO.File]::ReadAllText($file.FullName) } catch {}
                    if ($txt.Length -gt 65536) { $txt = $txt.Substring(0, 65536) }
                    $th = Get-CommandThreat $txt
                    if ($th) { $sev = $th.Severity; $why = '시작 폴더 배치/스크립트: ' + ($th.Reasons -join ', ') }
                }
            }
            if ($sev) {
                $out += New-Finding -Category '시작 프로그램(폴더)' -Severity $sev -Title "시작 폴더의 의심 파일: $($file.Name)" `
                    -Detail $why -Location $file.FullName -FixType 'QuarantineFile' -FixData @{ Path = $file.FullName } `
                    -FixLabel '격리 폴더로 이동' -NeedsAdmin:$f.Admin -Recommended:($sev -eq 'High')
            }
        }
    }
    return $out
}

function Find-ShortcutThreats {
    $out = @()
    $dirs = @(
        @{ Path = [Environment]::GetFolderPath('Desktop'); Recurse = $false; Admin = $false },
        @{ Path = (Join-Path $env:PUBLIC 'Desktop'); Recurse = $false; Admin = $true },
        @{ Path = [Environment]::GetFolderPath('Programs'); Recurse = $true; Admin = $false },
        @{ Path = [Environment]::GetFolderPath('CommonPrograms'); Recurse = $true; Admin = $true },
        @{ Path = (Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch'); Recurse = $true; Admin = $false }
    )
    foreach ($p in @($ExtraShortcutPath)) { if ($p) { $dirs += @{ Path = $p; Recurse = $true; Admin = $false } } }
    $seen = @{}
    foreach ($d in $dirs) {
        if (-not $d.Path -or -not (Test-Path -LiteralPath $d.Path)) { continue }
        $files = if ($d.Recurse) { Get-ChildItem -LiteralPath $d.Path -Filter *.lnk -File -Recurse -Force -ErrorAction SilentlyContinue }
                 else { Get-ChildItem -LiteralPath $d.Path -Filter *.lnk -File -Force -ErrorAction SilentlyContinue }
        foreach ($file in $files) {
            if ($seen.ContainsKey($file.FullName)) { continue }; $seen[$file.FullName] = 1
            $sc = Read-Shortcut $file.FullName
            if (-not $sc -or -not $sc.Target) { continue }
            $leaf = [IO.Path]::GetFileName($sc.Target)
            if ($leaf -match $Script:BrowserExeRegex) {
                $urls = @([regex]::Matches($sc.Args, $Script:UrlRegex) | ForEach-Object { $_.Value } | Where-Object { -not (Test-Allowed (Get-UrlHost $_)) })
                $loadExt = $sc.Args -match '(?i)--load-extension'
                if ($urls.Count -gt 0 -or $loadExt) {
                    $why = @()
                    if ($urls.Count) { $why += "브라우저 바로가기에 광고 주소가 붙어 있음: $($urls -join ', ')" }
                    if ($loadExt) { $why += '브라우저 바로가기가 확장 프로그램을 강제로 로드함(--load-extension)' }
                    $out += New-Finding -Category '바로가기 변조' -Severity 'High' -Title "변조된 브라우저 바로가기: $($file.Name)" `
                        -Detail (($why -join "`n") + "`n파일: $($file.FullName)`n인수: $($sc.Args)") -Location $file.FullName `
                        -FixType 'StripShortcutUrl' -FixData @{ Path = $file.FullName } -FixLabel '바로가기에서 광고 주소 제거(백업)' `
                        -NeedsAdmin:$d.Admin -Recommended
                }
            } elseif ($file.BaseName -match '(?i)(chrome|edge|whale|firefox|brave|internet|크롬|엣지|웨일|인터넷)' -and
                      ($leaf -match '(?i)^(cmd|wscript|cscript|mshta|powershell|rundll32)\.exe$' -or $leaf -match '(?i)\.(bat|cmd|vbs|js|url|hta)$')) {
                $out += New-Finding -Category '바로가기 변조' -Severity 'High' -Title "브라우저로 위장한 바로가기: $($file.Name)" `
                    -Detail "브라우저 대신 '$leaf'을(를) 실행함`n대상: $($sc.Target) $($sc.Args)" -Location $file.FullName `
                    -FixType 'QuarantineFile' -FixData @{ Path = $file.FullName } -FixLabel '격리 폴더로 이동' -NeedsAdmin:$d.Admin -Recommended
            }
        }
    }
    return $out
}

function Get-ExtensionName($Manifest, [string]$Dir) {
    $name = [string](Get-JsonPath $Manifest @('name'))
    if ($name -match '^__MSG_(.+)__$') {
        $key = $Matches[1]
        $locs = @()
        $dl = [string](Get-JsonPath $Manifest @('default_locale'))
        foreach ($l in @('ko', $dl, 'en', 'en_US')) { if ($l) { $locs += $l } }
        foreach ($l in $locs) {
            $msg = Read-JsonFile (Join-Path $Dir "_locales\$l\messages.json")
            if ($msg -is [System.Collections.IDictionary]) {
                foreach ($mk in $msg.Keys) {
                    if ($mk -ieq $key) { $m = Get-JsonPath $msg[$mk] @('message'); if ($m) { return [string]$m } }
                }
            }
        }
    }
    if (-not $name) { $name = '(이름 없음)' }
    return $name
}

function Find-ChromiumThreats($B) {
    $out = @()
    if (-not (Test-Path -LiteralPath $B.UserData)) { return $out }
    $localState = Read-JsonFile (Join-Path $B.UserData 'Local State')
    $profiles = Get-ChildItem -LiteralPath $B.UserData -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -notin @('System Profile', 'Guest Profile') -and (Test-Path -LiteralPath (Join-Path $_.FullName 'Preferences')) }

    foreach ($prof in $profiles) {
        $pname = [string](Get-JsonPath $localState @('profile', 'info_cache', $prof.Name, 'name'))
        $tag = if ($pname) { "[$($B.Label) · $pname]" } else { "[$($B.Label) · $($prof.Name)]" }
        $prefs = Read-JsonFile (Join-Path $prof.FullName 'Preferences')
        $secure = Read-JsonFile (Join-Path $prof.FullName 'Secure Preferences')
        if (-not $prefs) { continue }

        # 1) 알림 허용 사이트 — 화면 구석 광고 팝업의 가장 흔한 원인
        $allowed = @()
        $ex = Get-JsonPath $prefs @('profile', 'content_settings', 'exceptions', 'notifications')
        if ($ex -is [System.Collections.IDictionary]) {
            foreach ($k in $ex.Keys) {
                $v = $ex[$k]
                if ($v -is [System.Collections.IDictionary] -and $v.ContainsKey('setting') -and [int]$v['setting'] -eq 1) { $allowed += (Get-UrlHost $k) }
            }
        }
        $allowed = @($allowed | Where-Object { $_ } | Select-Object -Unique)
        if ($allowed.Count -gt 0) {
            $unknown = @($allowed | Where-Object { -not (Test-KnownGoodHost $_) })
            $spam = @($unknown | Where-Object { Test-SpamHost $_ })
            $sev = if ($spam.Count -gt 0) { 'High' } elseif ($unknown.Count -gt 0) { 'Medium' } else { 'Low' }
            $det = "허용된 사이트: {0}" -f ($allowed -join ', ')
            if ($spam.Count) { $det += "`n광고 알림 사이트로 의심: " + ($spam -join ', ') }
            $out += New-Finding -Category '브라우저 알림' -Severity $sev `
                -Title "$tag 알림(푸시)을 허용한 사이트 $($allowed.Count)개" `
                -Detail $det -Location "$($B.Name)|$($prof.Name)|notifications" `
                -FixType 'BlockNotifications' -FixData @{ Browser = $B.Name } -FixLabel '브라우저 알림 전체 차단 정책 적용' `
                -Recommended:($sev -eq 'High') `
                -Advice "꼭 필요한 사이트의 알림은 이 폴더의 notify_allow.txt에 주소를 적고 '보호 켜기'를 다시 실행하면 허용됩니다."
        }

        # 2) 팝업 허용 사이트(정보)
        $pop = Get-JsonPath $prefs @('profile', 'content_settings', 'exceptions', 'popups')
        $popAllowed = @()
        if ($pop -is [System.Collections.IDictionary]) {
            foreach ($k in $pop.Keys) { $v = $pop[$k]; if ($v -is [System.Collections.IDictionary] -and $v.ContainsKey('setting') -and [int]$v['setting'] -eq 1) { $popAllowed += (Get-UrlHost $k) } }
        }
        $popUnknown = @($popAllowed | Where-Object { $_ -and -not (Test-KnownGoodHost $_) } | Select-Object -Unique)
        if ($popUnknown.Count -gt 0) {
            $popSpam = @($popUnknown | Where-Object { Test-SpamHost $_ })
            $psev = if ($popSpam.Count) { 'Medium' } else { 'Info' }
            $pdet = "모르는 사이트가 있으면 삭제하세요: {0}" -f ($popUnknown -join ', ')
            if ($popSpam.Count) { $pdet += "`n광고 사이트로 의심: " + ($popSpam -join ', ') }
            $out += New-Finding -Category '브라우저 팝업' -Severity $psev -Title "$tag 팝업을 허용한 사이트 $($popUnknown.Count)개" `
                -Detail $pdet -Location "$($B.Name)|$($prof.Name)|popups" `
                -Advice '설정 > 개인정보 및 보안 > 사이트 설정 > 팝업 및 리디렉션 에서 모르는 사이트를 삭제하세요. (은행·관공서 사이트는 그대로 두세요)'
        }

        # 3) 시작 페이지 / 홈페이지 / 기본 검색엔진 변조
        $startup = @()
        if ([int](Get-JsonPath $prefs @('session', 'restore_on_startup')) -eq 4) {
            $su = Get-JsonPath $prefs @('session', 'startup_urls'); if ($su) { $startup += @($su) }
        }
        $homePage = [string](Get-JsonPath $prefs @('homepage'))
        if ($homePage -and (Get-JsonPath $prefs @('homepage_is_newtabpage')) -ne $true) { $startup += $homePage }
        $badStart = @($startup | Where-Object { $_ -and $_ -notmatch '^(?i)(chrome|edge|whale|about):' -and -not (Test-KnownGoodHost (Get-UrlHost $_)) } | Select-Object -Unique)
        if ($badStart.Count -gt 0) {
            $out += New-Finding -Category '브라우저 설정 변조' -Severity 'Medium' -Title "$tag 시작 페이지/홈페이지가 낯선 주소로 설정됨" `
                -Detail ($badStart -join "`n") -Location "$($B.Name)|$($prof.Name)|startup" `
                -Advice '설정 > 시작 그룹(또는 시작, 홈 및 새 탭) 에서 낯선 주소를 지우세요. 직접 설정한 주소라면 무시해도 됩니다.'
        }
        $dsp = [string](Get-JsonPath $prefs @('default_search_provider_data', 'template_url_data', 'url'))
        if ($dsp -and -not (Test-KnownGoodHost (Get-UrlHost $dsp))) {
            $out += New-Finding -Category '브라우저 설정 변조' -Severity 'High' -Title "$tag 기본 검색엔진이 낯선 사이트로 바뀜" `
                -Detail $dsp -Location "$($B.Name)|$($prof.Name)|search" `
                -Advice '설정 > 검색엔진 > 검색엔진 및 사이트 검색 관리 에서 Google/Naver 등으로 바꾸고 낯선 항목을 삭제하세요.'
        }

        # 4) 확장 프로그램
        $ext = @{}
        foreach ($src in @($secure, $prefs)) {
            $s = Get-JsonPath $src @('extensions', 'settings')
            if ($s -is [System.Collections.IDictionary]) {
                foreach ($id in $s.Keys) {
                    if (-not $ext.ContainsKey($id)) { $ext[$id] = @{} }
                    $e = $s[$id]
                    if ($e -is [System.Collections.IDictionary]) { foreach ($kk in $e.Keys) { if (-not $ext[$id].ContainsKey($kk)) { $ext[$id][$kk] = $e[$kk] } } }
                }
            }
        }
        $infoNames = @()
        foreach ($id in $ext.Keys) {
            $e = $ext[$id]
            $loc = if ($e.ContainsKey('location')) { [int]$e['location'] } else { -1 }
            if ($loc -in 5, 10) { continue }                         # 브라우저 내장 구성요소
            if (-not $e.ContainsKey('path') -and -not $e.ContainsKey('manifest')) { continue }
            $dir = ''
            if ($e.ContainsKey('path')) {
                $rp = [string]$e['path']
                $dir = if ([IO.Path]::IsPathRooted($rp)) { $rp } else { Join-Path (Join-Path $prof.FullName 'Extensions') $rp }
            }
            $man = $e['manifest']
            if (-not ($man -is [System.Collections.IDictionary]) -and $dir) { $man = Read-JsonFile (Join-Path $dir 'manifest.json') }
            if (-not ($man -is [System.Collections.IDictionary])) { continue }
            $name = Get-ExtensionName $man $dir
            $upd = [string](Get-JsonPath $man @('update_url'))
            $store = ($e['from_webstore'] -eq $true) -or ($upd -match '(?i)(clients2\.google\.com|edge\.microsoft\.com|naver\.com|brave\.com)')
            $dr = $e['disable_reasons']
            $enabled = -not (($dr -is [array] -and $dr.Count -gt 0) -or (($dr -is [int]) -and $dr -ne 0) -or ($e.ContainsKey('state') -and [int]$e['state'] -eq 0))
            $perms = @()
            foreach ($pk in @('permissions', 'host_permissions')) { $pv = Get-JsonPath $man @($pk); if ($pv) { $perms += @($pv | Where-Object { $_ -is [string] }) } }
            $cs = Get-JsonPath $man @('content_scripts'); if ($cs) { foreach ($c in @($cs)) { $m = Get-JsonPath $c @('matches'); if ($m) { $perms += @($m) } } }
            $broad = [bool]($perms | Where-Object { $_ -match '^(<all_urls>|\*://\*/\*|https?://\*/\*)$' })
            $state = if ($enabled) { '사용 중' } else { '사용 안 함' }
            $label = "$name ($id, $state)"
            $sev = $null; $why = ''
            if ($loc -in 7, 9) { $sev = 'High'; $why = '정책(관리자 설정)으로 강제 설치되어 사용자가 지울 수 없는 확장 프로그램' }
            elseif ($loc -in 2, 3, 6 -and $store) { $sev = $null }   # 웹스토어 확장을 Adobe·Google 등이 자동 설치(정상인 경우가 대부분)
            elseif ($loc -in 2, 3, 6) { $sev = 'Medium'; $why = '다른 프로그램이 웹스토어 밖에서 몰래 설치한 확장 프로그램' }
            elseif ($loc -in 4, 8) { $sev = 'Medium'; $why = '웹스토어가 아닌 폴더에서 직접 로드된 확장 프로그램' }
            elseif (-not $store) { $sev = 'Medium'; $why = '공식 웹스토어 출처가 아닌 확장 프로그램' }
            elseif ($broad -and $name -match '(?i)(search|coupon|shopping|deal|price|saving|new ?tab|start ?page|홈|검색|쿠폰|쇼핑|최저가|할인|가격|pdf|convert|download|weather|movie|stream|tv|sports|game|recipe|map|package|track)') {
                $sev = 'Low'; $why = '모든 사이트를 읽고 바꿀 수 있는 권한 + 광고형 확장에서 흔한 이름'
            }
            if ($sev) {
                $out += New-Finding -Category '확장 프로그램' -Severity $sev -Title "$tag 의심 확장 프로그램: $name" `
                    -Detail "$why`nID: $id / 상태: $state / 모든 사이트 접근: $(if($broad){'예'}else{'아니오'})" `
                    -Location "$($B.Name)|$($prof.Name)|ext|$id" -FixType 'BlockExtension' `
                    -FixData @{ Browser = $B.Name; Id = $id } -FixLabel '확장 프로그램 차단(정책 차단목록 등록)' -Recommended:($sev -eq 'High') `
                    -Advice "직접 설치해 쓰는 확장이라면 무시하세요. 모르는 것이면 $($B.Label) 주소창에 $(if($B.Name -eq 'Edge'){'edge'}else{'chrome'})://extensions 를 입력해 삭제하세요."
            } else { $infoNames += $label }
        }
        if ($infoNames.Count -gt 0) {
            $out += New-Finding -Category '확장 프로그램' -Severity 'Info' -Title "$tag 설치된 확장 프로그램 $($infoNames.Count)개 (웹스토어 출처)" `
                -Detail (($infoNames | Sort-Object) -join "`n") -Location "$($B.Name)|$($prof.Name)|extlist" `
                -Advice '모르는 확장 프로그램이 있으면 삭제하세요. 광고 확장은 대개 검색·쿠폰·PDF·날씨 같은 이름을 씁니다.'
        }
    }
    return $out
}

function Find-FirefoxThreats($B) {
    $out = @()
    if (-not (Test-Path -LiteralPath $B.UserData)) { return $out }
    foreach ($prof in Get-ChildItem -LiteralPath $B.UserData -Directory -ErrorAction SilentlyContinue) {
        $uj = Join-Path $prof.FullName 'user.js'
        if (Test-Path -LiteralPath $uj) {
            $out += New-Finding -Category '브라우저 설정 변조' -Severity 'Medium' -Title "[파이어폭스 · $($prof.Name)] user.js 로 설정이 강제됨" `
                -Detail "user.js 파일은 직접 만들지 않았다면 광고 프로그램이 홈페이지·검색엔진을 고정하는 데 씁니다.`n$uj" `
                -Location $uj -FixType 'QuarantineFile' -FixData @{ Path = $uj } -FixLabel 'user.js 격리'
        }
        $pj = Join-Path $prof.FullName 'prefs.js'
        if (Test-Path -LiteralPath $pj) {
            $line = Get-Content -LiteralPath $pj -Encoding UTF8 -ErrorAction SilentlyContinue | Where-Object { $_ -match 'browser\.startup\.homepage"' } | Select-Object -First 1
            if ($line -and $line -match ',\s*"([^"]+)"') {
                $bad = @(($Matches[1] -split '\|') | Where-Object { $_ -notmatch '^(?i)about:' -and -not (Test-KnownGoodHost (Get-UrlHost $_)) })
                if ($bad.Count) {
                    $out += New-Finding -Category '브라우저 설정 변조' -Severity 'Medium' -Title "[파이어폭스 · $($prof.Name)] 홈페이지가 낯선 주소" `
                        -Detail ($bad -join "`n") -Location "$pj|home" -Advice '설정 > 홈 에서 홈페이지를 바꾸세요.'
                }
            }
        }
    }
    return $out
}

function Find-PolicyHijack {
    $out = @()
    $ourValues = @('DefaultNotificationsSetting', 'AbusiveExperienceInterventionEnforce', 'AdsSettingForIntrusiveAdsSites', 'SmartScreenEnabled',
        'SmartScreenPuaEnabled', 'EdgeShoppingAssistantEnabled', 'ShowRecommendationsEnabled', 'DnsOverHttpsMode', 'DnsOverHttpsTemplates')
    $hijackValues = @('HomepageLocation', 'NewTabPageLocation', 'DefaultSearchProviderSearchURL', 'DefaultSearchProviderNewTabURL',
        'DefaultSearchProviderSuggestURL', 'ProxyServer', 'ProxyPacUrl', 'ExtensionSettings', 'CommandLineFlagSecurityWarningsEnabled')
    $hijackLists = @('RestoreOnStartupURLs', 'ExtensionInstallForcelist', 'NotificationsAllowedForUrls', 'PopupsAllowedForUrls')
    foreach ($b in $Script:Browsers) {
        foreach ($hive in @('HKEY_LOCAL_MACHINE', 'HKEY_CURRENT_USER')) {
            $k = "$hive\$($b.Policy)"
            $p = "Registry::$k"
            if (-not (Test-Path -LiteralPath $p)) { continue }
            $item = Get-Item -LiteralPath $p
            $admin = ($hive -eq 'HKEY_LOCAL_MACHINE')
            foreach ($n in $item.GetValueNames()) {
                if ($n -in $ourValues) { continue }
                if ($n -in $hijackValues -or ($b.Kind -eq 'Firefox' -and $n -in @('Homepage', 'SearchEngines'))) {
                    $v = [string]$item.GetValue($n)
                    if ($n -eq 'ProxyMode' -and $v -in @('direct', 'system')) { continue }
                    $out += New-Finding -Category '브라우저 정책 하이재킹' -Severity 'High' -Title "[$($b.Label)] 정책으로 '$n' 값이 강제됨" `
                        -Detail "사용자가 바꿀 수 없도록 강제된 설정입니다. 직접 설정하지 않았다면 광고 프로그램이 만든 것입니다.`n값: $v" `
                        -Location "$k\$n" -FixType 'RemoveRegValue' -FixData @{ Key = $k; Name = $n } -FixLabel '정책 값 백업 후 삭제' `
                        -NeedsAdmin:$admin -Recommended
                }
            }
            foreach ($sub in $hijackLists) {
                $sk = "$k\$sub"
                if (-not (Test-Path -LiteralPath "Registry::$sk")) { continue }
                $si = Get-Item -LiteralPath "Registry::$sk"
                $ours = @()
                $ours = @(Get-ProtectState | ForEach-Object { $_.Id })
                foreach ($n in $si.GetValueNames()) {
                    $v = [string]$si.GetValue($n)
                    if ($ours -contains "$sk|$n") { continue }   # 이 도구가 넣은 알림 허용 예외
                    $sev = if ($sub -in @('ExtensionInstallForcelist', 'RestoreOnStartupURLs')) { 'High' }
                           elseif (-not (Test-KnownGoodHost (Get-UrlHost $v))) { 'High' } else { 'Medium' }
                    $what = switch ($sub) {
                        'ExtensionInstallForcelist'   { '사용자가 지울 수 없게 확장 프로그램을 강제 설치' }
                        'RestoreOnStartupURLs'        { '브라우저를 켤 때마다 이 주소를 강제로 엶' }
                        'NotificationsAllowedForUrls' { '이 사이트의 알림(푸시 광고)을 강제로 허용' }
                        'PopupsAllowedForUrls'        { '이 사이트의 팝업 창을 강제로 허용 — 직접 설정하지 않았다면 광고 팝업 원인' }
                    }
                    $out += New-Finding -Category '브라우저 정책 하이재킹' -Severity $sev -Title "[$($b.Label)] 정책 목록 '$sub'에 강제 항목: $v" `
                        -Detail "$what`n위치: $sk ($n)" -Location "$sk\$n" -FixType 'RemoveRegValue' -FixData @{ Key = $sk; Name = $n } `
                        -FixLabel '정책 항목 백업 후 삭제' -NeedsAdmin:$admin -Recommended:($sev -eq 'High')
                }
            }
            if ($b.Kind -eq 'Firefox') {
                foreach ($sub in @('Homepage', 'Extensions\Install', 'ExtensionSettings')) {
                    if (Test-Path -LiteralPath "Registry::$k\$sub") {
                        $out += New-Finding -Category '브라우저 정책 하이재킹' -Severity 'High' -Title "[파이어폭스] 정책 '$sub' 강제 설정" `
                            -Detail '직접 설정하지 않았다면 광고 프로그램이 만든 것입니다.' -Location "$k\$sub" -FixType 'RemoveRegKey' `
                            -FixData @{ Key = "$k\$sub" } -FixLabel '정책 키 백업 후 삭제' -NeedsAdmin:$admin -Recommended
                    }
                }
            }
        }
        # 외부(레지스트리) 확장 설치
        if ($b.ExtReg) {
            foreach ($root in @("HKEY_LOCAL_MACHINE\SOFTWARE\$($b.ExtReg)", "HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\$($b.ExtReg)", "HKEY_CURRENT_USER\Software\$($b.ExtReg)")) {
                if (-not (Test-Path -LiteralPath "Registry::$root")) { continue }
                foreach ($sk in Get-ChildItem -LiteralPath "Registry::$root" -ErrorAction SilentlyContinue) {
                    $id = $sk.PSChildName
                    $upd = [string]$sk.GetValue('update_url'); $crx = [string]$sk.GetValue('path')
                    if (-not $upd -and -not $crx) { continue }      # 설치 출처가 없는 빈 항목(아무것도 설치하지 않음)
                    if ($upd -match '(?i)^https://(clients2\.google\.com/service/update2/crx|edge\.microsoft\.com/extensionwebstorebase)') {
                        $sev = 'Low'; $why = '공식 웹스토어 확장을 다른 프로그램(예: Adobe, Google Drive)이 자동 설치하도록 등록함'
                    } else {
                        $sev = 'Medium'; $why = '웹스토어가 아닌 곳에서 확장 프로그램을 설치하도록 등록됨 — 광고 확장의 대표적인 설치 방식'
                    }
                    $out += New-Finding -Category '확장 프로그램' -Severity $sev -Title "[$($b.Label)] 다른 프로그램이 등록한 확장 설치 항목: $id" `
                        -Detail "$why`n레지스트리: $root\$id`n출처: $upd$crx" -Location "$root\$id" -FixType 'BlockExtension' `
                        -FixData @{ Browser = $b.Name; Id = $id } -FixLabel '등록 항목 삭제 + 확장 차단' -NeedsAdmin:($root -like 'HKEY_LOCAL_MACHINE*') `
                        -Advice '모르는 확장이면 치료하세요. Adobe Acrobat·Google Drive처럼 아는 프로그램이 넣은 것이라면 그대로 두어도 됩니다.'
                }
            }
        }
    }
    return $out
}

function Find-HostsThreats {
    $out = @()
    $hp = Join-Path $env:WINDIR 'System32\drivers\etc\hosts'
    if (-not (Test-Path -LiteralPath $hp)) { return $out }
    $lines = @(Get-Content -LiteralPath $hp -ErrorAction SilentlyContinue)
    $important = '(?i)(google|naver|daum|kakao|microsoft|windows|bing|live\.com|apple|facebook|youtube|yahoo|nate|bank|kbstar|shinhan|woori|hana|nonghyup|ibk|kebhana|citibank|toss|paypal)'
    $security = '(?i)(windowsupdate|update\.microsoft|wdcp\.microsoft|smartscreen|ahnlab|\bv3\b|malwarebytes|avast|avg\.com|kaspersky|eset|norton|bitdefender|mcafee|trendmicro|hauri|virustotal|alyac|estsecurity|adwcleaner)'
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $l = $lines[$i].Trim()
        if (-not $l -or $l.StartsWith('#') -or $l -match 'PopupShield') { continue }
        $parts = (($l -split '#')[0].Trim()) -split '\s+'
        if ($parts.Count -lt 2) { continue }
        $ip = $parts[0]; $names = $parts[1..($parts.Count - 1)]
        $loop = $ip -in @('127.0.0.1', '0.0.0.0', '::1', '::', '::0')
        $sev = $null; $why = ''
        foreach ($n in $names) {
            if (-not $loop) {
                if ($n -match $important) { $sev = 'High'; $why = "주요 사이트($n)를 다른 서버($ip)로 몰래 연결함" }
                elseif (-not $sev) { $sev = 'Medium'; $why = "$n 을(를) $ip 로 연결함(직접 넣은 것이 아니라면 의심)" }
            } elseif ($n -match $security) { $sev = 'High'; $why = "보안·업데이트 사이트($n)를 차단함 — 악성코드가 백신을 막는 수법" }
        }
        if ($sev) {
            $out += New-Finding -Category 'hosts 파일' -Severity $sev -Title "hosts 파일 변조 ($($i + 1)번째 줄)" -Detail "$why`n내용: $l" `
                -Location "hosts:$($i + 1)" -FixType 'HostsDisableLines' -FixData @{ Line = $i; Text = $lines[$i] } -FixLabel '해당 줄 주석 처리(백업)' `
                -NeedsAdmin -Recommended:($sev -eq 'High')
        }
    }
    return $out
}

function Find-NetworkThreats {
    $out = @()
    $isKey = 'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
    try {
        $is = Get-Item -LiteralPath "Registry::$isKey"
        $pe = $is.GetValue('ProxyEnable'); $ps = [string]$is.GetValue('ProxyServer'); $pac = [string]$is.GetValue('AutoConfigURL')
        if ($pe -eq 1 -and $ps) {
            $sev = if ($ps -match '^(?i)(http=)?(127\.0\.0\.1|localhost)') { 'Medium' } else { 'Medium' }
            $out += New-Finding -Category '네트워크 설정' -Severity $sev -Title "프록시 서버가 켜져 있음: $ps" `
                -Detail '광고 프로그램은 프록시로 모든 웹페이지에 광고를 끼워 넣습니다. 학교·회사·VPN 설정이라면 그대로 두세요.' `
                -Location "$isKey\ProxyServer" -FixType 'DisableProxy' -FixData @{} -FixLabel '프록시 끄기(백업)'
        }
        if ($pac) {
            $out += New-Finding -Category '네트워크 설정' -Severity 'Medium' -Title "자동 프록시 스크립트(PAC)가 설정됨: $pac" `
                -Detail '직접 설정하지 않았다면 광고·피싱 페이지로 돌리는 데 쓰일 수 있습니다.' -Location "$isKey\AutoConfigURL" `
                -FixType 'DisableProxy' -FixData @{} -FixLabel '자동 프록시 끄기(백업)'
        }
    } catch {}

    # DNS (정보)
    $known = '^(168\.126\.63\.[12]|210\.220\.163\.82|219\.250\.36\.130|164\.124\.101\.2|203\.248\.252\.2|164\.124\.107\.9|8\.8\.[48]\.[48]|1\.[01]\.[01]\.1|9\.9\.9\.9|149\.112\.112\.112|94\.140\.1[45]\.1[45]|208\.67\.22[02]\.22[02]|10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.|169\.254\.|127\.|fe80:|fec0:|::1|fd)'
    try {
        $dns = Get-DnsClientServerAddress -AddressFamily IPv4 -ErrorAction Stop | Where-Object { $_.ServerAddresses.Count -gt 0 }
        $odd = @()
        foreach ($d in $dns) { foreach ($s in $d.ServerAddresses) { if ($s -notmatch $known) { $odd += "$($d.InterfaceAlias): $s" } } }
        if ($odd.Count) {
            $out += New-Finding -Category '네트워크 설정' -Severity 'Low' -Title '잘 알려지지 않은 DNS 서버 사용' -Detail ($odd -join "`n") `
                -Location 'dns' -Advice '학교·회사·통신사 DNS일 수 있습니다. 모르는 주소라면 네트워크 설정에서 "자동으로 받기"로 바꾸세요.'
        }
    } catch {}
    return $out
}

function Find-WmiThreats {
    $out = @()
    try {
        $consumers = @(Get-CimInstance -Namespace root\subscription -ClassName __EventConsumer -ErrorAction Stop)
        $bindings = @(Get-CimInstance -Namespace root\subscription -ClassName __FilterToConsumerBinding -ErrorAction SilentlyContinue)
    } catch {
        if (-not (Test-Admin)) {
            $out += New-Finding -Category 'WMI 지속 실행' -Severity 'Info' -Title 'WMI 숨은 자동실행은 관리자 권한에서만 검사됩니다' -Detail '관리자 권한으로 실행하면 추가 검사합니다.' -Location 'wmi'
        }
        return $out
    }
    foreach ($c in $consumers) {
        $cls = $c.CimClass.CimClassName
        if ($cls -notin @('CommandLineEventConsumer', 'ActiveScriptEventConsumer')) { continue }
        if ($c.Name -match '(?i)^(SCM Event Log Consumer|BVTConsumer)$') { continue }
        $cmd = if ($cls -eq 'CommandLineEventConsumer') { "$($c.ExecutablePath) $($c.CommandLineTemplate)" } else { "$($c.ScriptFileName) $($c.ScriptText)" }
        if ($cmd.Length -gt 400) { $cmd = $cmd.Substring(0, 400) + ' …' }
        $filter = ''
        foreach ($bd in $bindings) { if ([string]$bd.Consumer -match [regex]::Escape([string]$c.Name)) { $filter = [string]$bd.Filter } }
        $out += New-Finding -Category 'WMI 지속 실행' -Severity 'High' -Title "WMI 숨은 자동실행 항목: $($c.Name)" `
            -Detail "종류: $cls`n명령: $cmd`n필터: $filter" -Location "wmi|$($c.Name)" -FixType 'RemoveWmi' `
            -FixData @{ Name = [string]$c.Name; Class = $cls } -FixLabel 'WMI 항목 삭제(내용 기록)' -NeedsAdmin -Recommended
    }
    return $out
}

function Find-IfeoAndHandlerThreats {
    $out = @()
    $ifeo = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
    foreach ($exe in @('chrome.exe', 'msedge.exe', 'whale.exe', 'firefox.exe', 'iexplore.exe', 'brave.exe', 'MsMpEng.exe', 'MpCmdRun.exe', 'mbam.exe', 'adwcleaner.exe')) {
        $k = "$ifeo\$exe"
        try {
            $it = Get-Item -LiteralPath "Registry::$k" -ErrorAction Stop
            $dbg = [string]$it.GetValue('Debugger')
            if ($dbg) {
                $out += New-Finding -Category '실행 가로채기' -Severity 'High' -Title "$exe 실행이 다른 프로그램으로 가로채짐(IFEO)" `
                    -Detail "Debugger 값: $dbg" -Location "$k\Debugger" -FixType 'RemoveRegValue' -FixData @{ Key = $k; Name = 'Debugger' } `
                    -FixLabel '가로채기 값 삭제(백업)' -NeedsAdmin -Recommended
            }
        } catch {}
    }
    foreach ($cls in @('http', 'https', 'ChromeHTML', 'MSEdgeHTM', 'WhaleHTML', 'BraveHTML', 'htmlfile')) {
        $k = "HKEY_CURRENT_USER\Software\Classes\$cls\shell\open\command"
        try {
            $it = Get-Item -LiteralPath "Registry::$k" -ErrorAction Stop
            $cmd = [string]$it.GetValue('')
            if ($cmd -and ($cmd -match '(?i)\b(cmd|wscript|cscript|mshta|powershell|rundll32)(\.exe)?\b' -or $cmd -match '(?i)\.(vbs|js|bat|hta)\b')) {
                $out += New-Finding -Category '실행 가로채기' -Severity 'High' -Title "웹 링크 열기($cls)가 다른 프로그램을 거쳐 실행됨" `
                    -Detail "명령: $cmd" -Location $k -FixType 'RemoveRegKey' -FixData @{ Key = "HKEY_CURRENT_USER\Software\Classes\$cls\shell\open\command" } `
                    -FixLabel '사용자 설정 삭제(백업) — 시스템 기본값으로 복귀' -Recommended
            }
        } catch {}
    }
    return $out
}

function Find-ServiceThreats {
    $out = @()
    try { $svcs = @(Get-CimInstance Win32_Service -ErrorAction Stop) } catch { return $out }
    foreach ($s in $svcs) {
        $path = [string]$s.PathName
        if (-not $path) { continue }
        $th = Get-CommandThreat $path
        $inUser = $path -match '(?i)\\(AppData|Users\\Public)\\|\\Temp\\'
        if (-not $th -and -not $inUser) { continue }
        $sev = if ($th) { $th.Severity } else { 'Medium' }
        $why = if ($th) { $th.Reasons -join ', ' } else { '서비스가 사용자 폴더/임시 폴더의 프로그램을 실행' }
        $out += New-Finding -Category '서비스' -Severity $sev -Title "의심 서비스: $($s.DisplayName) ($($s.Name))" `
            -Detail "$why`n경로: $path`n시작 유형: $($s.StartMode) / 상태: $($s.State)" -Location "svc|$($s.Name)" `
            -FixType 'DisableService' -FixData @{ Name = [string]$s.Name; StartMode = [string]$s.StartMode } -FixLabel '서비스 중지·사용 안 함' `
            -NeedsAdmin -Recommended:($sev -eq 'High')
    }
    return $out
}

function Find-PupPrograms {
    $out = @()
    $rx = '(?i)(toolbar|search ?protect|mindspark|conduit|babylon|wajam|webcake|crossrider|superfish|linkury|smartbar|mywebsearch|ask\.com|delta ?search|sweet ?page|snap\.do|search ?awesome|search ?encrypt|search ?baron|web ?companion|segurazo|reimage|restoro|pc ?optimizer|driver ?(booster|updater|support|easy)|advanced ?system ?care|one ?safe|mypc ?backup|shopping ?(helper|assistant)|coupon|deal ?finder|price ?(meter|comparison)|browser ?(assistant|safeguard)|wave ?browser|onelaunch|shift ?browser|webnavigator|weknow|clara ?browser|easy ?(recipes|weather|pdf ?combine)|pdf ?(power|pro ?online|converter ?online)|movie ?search|news ?search|광고|쿠폰|최저가|가격 ?비교|쇼핑 ?도우미|무료 ?(영화|드라마|웹툰))'
    $roots = @(
        'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
        'HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall',
        'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Uninstall'
    )
    foreach ($r in $roots) {
        if (-not (Test-Path -LiteralPath "Registry::$r")) { continue }
        foreach ($k in Get-ChildItem -LiteralPath "Registry::$r" -ErrorAction SilentlyContinue) {
            $dn = [string]$k.GetValue('DisplayName')
            if (-not $dn -or $dn -notmatch $rx -or (Test-Allowed $dn)) { continue }
            $un = [string]$k.GetValue('QuietUninstallString'); if (-not $un) { $un = [string]$k.GetValue('UninstallString') }
            $pub = [string]$k.GetValue('Publisher'); $dt = [string]$k.GetValue('InstallDate')
            $out += New-Finding -Category '광고 의심 프로그램' -Severity 'Medium' -Title "광고형(PUP) 의심 프로그램: $dn" `
                -Detail "제조사: $pub / 설치일: $dt`n제거 명령: $un" -Location "$r\$($k.PSChildName)" -FixType 'RunUninstaller' `
                -FixData @{ Command = $un; Name = $dn } -FixLabel '제거 프로그램 실행(화면 안내를 따르세요)' `
                -Advice '직접 설치한 프로그램이 아니라면 설정 > 앱 > 설치된 앱 에서 제거하세요.'
        }
    }
    return $out
}

# 알려진 광고 프로그램: 설치 목록·시작 항목·예약 작업·폴더·실행 중 프로세스를 한 묶음으로 찾아 한 번에 치료
function Find-KnownAdware {
    $out = @()
    $uninstRoots = @(
        'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Uninstall',
        'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
        'HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall'
    )
    $runKeys = @(
        'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run',
        'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\RunOnce',
        'HKEY_LOCAL_MACHINE\Software\Microsoft\Windows\CurrentVersion\Run',
        'HKEY_LOCAL_MACHINE\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'
    )
    $tasks = @(); try { $tasks = @(Get-ScheduledTask -ErrorAction Stop) } catch {}
    $procs = @(Get-CimInstance Win32_Process -Property ProcessId, Name, ExecutablePath -ErrorAction SilentlyContinue)
    $profileRoot = $env:USERPROFILE.TrimEnd('\') + '\'

    foreach ($a in $Script:KnownAdware) {
        $rx = $a.Rx
        $folders = New-Object System.Collections.Generic.List[string]
        $ev = New-Object System.Collections.Generic.List[string]
        $uKeys = @(); $runVals = @(); $taskList = @(); $admin = $false
        $addFolder = {
            param([string]$p)
            if (-not $p) { return }
            $p = [Environment]::ExpandEnvironmentVariables($p).Trim().Trim('"').TrimEnd('\')
            # 안전장치: 폴더 경로 자체가 광고 프로그램 이름과 맞고, 드라이브 루트·사용자 폴더 루트가 아니어야 함
            if ($p.Length -lt 8 -or -not (Test-Path -LiteralPath $p -PathType Container) -or ("$p\" -notmatch $rx)) { return }
            if (($p.Split('\') | Where-Object { $_ }).Count -lt 4) { return }
            if (-not $folders.Contains($p)) { $folders.Add($p) }
        }
        foreach ($f in $a.Folders) { & $addFolder $f }

        foreach ($r in $uninstRoots) {
            if (-not (Test-Path -LiteralPath "Registry::$r")) { continue }
            foreach ($k in Get-ChildItem -LiteralPath "Registry::$r" -ErrorAction SilentlyContinue) {
                $dn = [string]$k.GetValue('DisplayName'); if (-not $dn) { continue }
                $pub = [string]$k.GetValue('Publisher')
                if ("$dn | $pub" -notmatch $rx) { continue }
                # 설치 목록 항목은 관리자 권한이 없으면 치료 때 건너뛴다(목록에 이름만 남을 뿐 실행되지 않음)
                $uKeys += "$r\$($k.PSChildName)"
                $ev.Add(("설치 목록: {0} (제조사 {1}, 설치일 {2})" -f $dn, $pub, [string]$k.GetValue('InstallDate')))
                & $addFolder ([string]$k.GetValue('InstallLocation'))
                $us = [string]$k.GetValue('UninstallString')
                if ($us -match '^\s*"?([^"]+?\.exe)') { & $addFolder (Split-Path $Matches[1] -Parent) }
            }
        }
        foreach ($rk in $runKeys) {
            $p = "Registry::$rk"
            if (-not (Test-Path -LiteralPath $p)) { continue }
            $it = Get-Item -LiteralPath $p
            foreach ($n in $it.GetValueNames()) {
                if (-not $n) { continue }
                $cmd = [string]$it.GetValue($n)
                if ("$n | $cmd" -notmatch $rx) { continue }
                $runVals += @{ Key = $rk; Name = $n }
                if ($rk -like 'HKEY_LOCAL_MACHINE*') { $admin = $true }
                $ev.Add("시작 프로그램: $n = $cmd")
                if ($cmd -match '^\s*"?([^"]+?\.exe)') { & $addFolder (Split-Path $Matches[1] -Parent) }
            }
        }
        foreach ($t in $tasks) {
            $acts = @($t.Actions | Where-Object { $_ -and $_.CimClass.CimClassName -eq 'MSFT_TaskExecAction' })
            $cmd = ($acts | ForEach-Object { "$($_.Execute) $($_.Arguments) $($_.WorkingDirectory)" }) -join ' '
            if ("$($t.TaskName) | $cmd" -notmatch $rx) { continue }
            $taskList += @{ TaskName = $t.TaskName; TaskPath = $t.TaskPath }
            $ev.Add("예약 작업: $($t.TaskPath)$($t.TaskName) [$($t.State)] → $($cmd.Trim())")
            foreach ($ac in $acts) {
                & $addFolder ([string]$ac.WorkingDirectory)
                if ([string]$ac.Execute -match '^\s*"?([A-Za-z]:\\[^"]+?\.exe)') { & $addFolder (Split-Path $Matches[1] -Parent) }
            }
        }
        if (-not ($uKeys.Count -or $runVals.Count -or $taskList.Count -or $folders.Count)) { continue }
        # 다른 후보 폴더 안에 들어 있는 하위 폴더는 빼서 상위 폴더만 격리
        $top = @($folders | Where-Object { $c = $_; -not ($folders | Where-Object { $_ -ne $c -and $c.StartsWith("$_\", [StringComparison]::OrdinalIgnoreCase) }) })
        $folders.Clear(); foreach ($x in $top) { $folders.Add($x) }

        foreach ($fd in $folders) {
            $ev.Add("설치 폴더: $fd")
            if (-not "$fd\".StartsWith($profileRoot, [StringComparison]::OrdinalIgnoreCase)) { $admin = $true }
            $pre = "$fd\"
            $running = @($procs | Where-Object { ([string]$_.ExecutablePath).StartsWith($pre, [StringComparison]::OrdinalIgnoreCase) } | ForEach-Object { $_.Name } | Select-Object -Unique)
            if ($running.Count) { $ev.Add("지금 실행 중: $($running -join ', ')") }
        }
        if (@($uKeys | Where-Object { $_ -like 'HKEY_LOCAL_MACHINE*' }).Count -and -not (Test-Admin)) { $ev.Add("('설정 > 앱' 목록의 이름은 관리자 권한으로 치료할 때 함께 지워집니다)") }
        $out += New-Finding -Category '광고 프로그램' -Severity 'High' -Title "광고 창을 띄우는 프로그램: $($a.Name)" `
            -Detail ($a.Why + "`n" + ($ev -join "`n")) -Location "adware|$($a.Name)" -FixType 'RemoveAdware' `
            -FixData @{ Name = $a.Name; Folders = @($folders); RunValues = @($runVals); Tasks = @($taskList); UninstallKeys = @($uKeys) } `
            -FixLabel '프로그램 종료 → 자동 실행 삭제 → 폴더 격리(모두 백업, 되돌리기 가능)' -NeedsAdmin:$admin -Recommended `
            -Advice '직접 설치해 쓰는 프로그램이 아니라면 치료하세요. 무료 프로그램을 설치할 때 "추가 프로그램 설치" 체크를 꼭 해제하세요.'
    }
    return $out
}

# 크롬 계열 방문 기록(History)에서 광고 중계 주소가 몇 건 남아 있는지 센다(SQLite를 열지 않고 바이트에서 주소만 찾음).
function Get-AdTraceStats([string]$HistoryPath) {
    if (-not (Test-Path -LiteralPath $HistoryPath)) { return $null }
    try {
        $fs = New-Object IO.FileStream($HistoryPath, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]'ReadWrite, Delete')
        $len = [int][Math]::Min($fs.Length, 400MB)
        $buf = New-Object byte[] $len
        $read = 0
        while ($read -lt $len) { $n = $fs.Read($buf, $read, $len - $read); if ($n -le 0) { break }; $read += $n }
        $fs.Close()
    } catch { return $null }
    $text = [Text.Encoding]::GetEncoding(28591).GetString($buf, 0, $read)
    $buf = $null
    $doms = @(Get-BlockDomains | ForEach-Object { [regex]::Escape($_) }) -join '|'
    $rxDom = [regex]('(?i)https?://(?:[a-z0-9\-]+\.)*(' + $doms + ')/[\x21-\x7e]{0,300}')
    $seen = New-Object 'System.Collections.Generic.HashSet[string]'
    $res = @{ Total = 0; Program = 0; Domains = @{}; ProgramHosts = @{} }
    foreach ($m in $rxDom.Matches($text)) {
        if (-not $seen.Add($m.Value)) { continue }
        $d = $m.Groups[1].Value.ToLowerInvariant()
        $res.Total++; $res.Domains[$d] = 1 + [int]$res.Domains[$d]
    }
    $pseen = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($m in ([regex]$Script:AdProgramUrlRegex).Matches($text)) {
        if (-not $pseen.Add($m.Value)) { continue }
        $h = $m.Groups[1].Value.ToLowerInvariant()
        $res.Program++; $res.ProgramHosts[$h] = 1 + [int]$res.ProgramHosts[$h]
        if ($seen.Add($m.Value)) { $res.Total++; $res.Domains[$h] = 1 + [int]$res.Domains[$h] }
    }
    return $res
}

function Get-ChromiumHistoryFiles($B) {
    $res = @()
    if ($B.Kind -ne 'Chromium' -or -not (Test-Path -LiteralPath $B.UserData)) { return $res }
    foreach ($prof in Get-ChildItem -LiteralPath $B.UserData -Directory -ErrorAction SilentlyContinue) {
        $h = Join-Path $prof.FullName 'History'
        if ($prof.Name -notin @('System Profile', 'Guest Profile') -and (Test-Path -LiteralPath $h)) { $res += [pscustomobject]@{ Profile = $prof.Name; Path = $h } }
    }
    return $res
}

function Find-AdWindowTraces($B) {
    $out = @()
    $ls = Read-JsonFile (Join-Path $B.UserData 'Local State')
    foreach ($hf in (Get-ChromiumHistoryFiles $B)) {
        $st = Get-AdTraceStats $hf.Path
        if (-not $st -or $st.Total -eq 0) { continue }
        $pname = [string](Get-JsonPath $ls @('profile', 'info_cache', $hf.Profile, 'name'))
        $tag = if ($pname) { "[$($B.Label) · $pname]" } else { "[$($B.Label) · $($hf.Profile)]" }
        $top = @($st.Domains.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 8 | ForEach-Object { "$($_.Key) $($_.Value)건" })
        $det = "방문 기록에 남은 광고 중계 주소: " + ($top -join ', ')
        $sev = 'Low'
        if ($st.Program -gt 0) {
            $sev = 'Medium'
            $det += "`n그중 $($st.Program)건은 PC에 설치된 광고 프로그램이 '보고 있는 사이트에 맞춰' 연 광고 탭 형태입니다(/ad/cpc_open.php 등). 경유 서버: " +
                (@($st.ProgramHosts.Keys) -join ', ')
        }
        $det += "`n(이미 치료했다면 지난 기록입니다. 방문 기록을 지우면 이 항목도 사라집니다.)"
        $out += New-Finding -Category '광고 창 흔적' -Severity $sev -Title "$tag 저절로 열린 광고 창 흔적 $($st.Total)건" -Detail $det `
            -Location "$($B.Name)|$($hf.Profile)|adtrace" `
            -Advice "'광고 프로그램' 항목을 치료하고, '보호 켜기'로 광고 중계 주소를 차단하세요(관리자 권한이면 hosts 파일까지 차단)."
    }
    return $out
}

function Find-DefenderStatus {
    $out = @()
    try {
        $st = Get-MpComputerStatus -ErrorAction Stop
        if ($st.AMRunningMode -match '(?i)passive|not running') { return $out }   # 다른 백신 사용 중
        if (-not $st.RealTimeProtectionEnabled) {
            $out += New-Finding -Category 'Windows 보안' -Severity 'Medium' -Title 'Windows 보안(Defender) 실시간 보호가 꺼져 있음' `
                -Detail '다른 백신을 쓰지 않는다면 켜 두세요.' -Location 'defender|rtp' -Advice '시작 > Windows 보안 > 바이러스 및 위협 방지 > 설정 관리 > 실시간 보호 켜기'
        }
        $mp = Get-MpPreference -ErrorAction Stop
        if ([int]$mp.PUAProtection -ne 1) {
            $out += New-Finding -Category 'Windows 보안' -Severity 'Low' -Title 'Windows 보안의 "광고형 앱(PUA) 차단"이 꺼져 있음' `
                -Detail '켜면 광고 프로그램이 함께 설치되는 것을 Windows가 막아 줍니다.' -Location 'defender|pua' -FixType 'EnablePUA' -FixData @{ Old = [int]$mp.PUAProtection } `
                -FixLabel 'PUA 차단 켜기' -NeedsAdmin -Recommended
        }
    } catch {}
    return $out
}

function Find-RunningBrowserThreats {
    $out = @()
    try {
        $procs = Get-CimInstance Win32_Process -Filter "Name='chrome.exe' OR Name='msedge.exe' OR Name='whale.exe' OR Name='brave.exe'" -ErrorAction Stop
        foreach ($p in $procs) {
            if ($p.CommandLine -match '(?i)--load-extension=("[^"]+"|\S+)') {
                $out += New-Finding -Category '실행 중인 브라우저' -Severity 'High' -Title "$($p.Name)가 강제 확장 프로그램을 달고 실행 중" `
                    -Detail "확장 경로: $($Matches[1])`n(바로가기·예약 작업 치료 후 브라우저를 완전히 껐다 켜세요)" -Location "proc|$($p.ProcessId)"
            }
        }
    } catch {}
    return $out
}

function Invoke-FullScan {
    $steps = @(
        @{ Name = '예약 작업'; Fn = { Find-TaskThreats } },
        @{ Name = '시작 프로그램(레지스트리)'; Fn = { Find-RunKeyThreats } },
        @{ Name = '시작 폴더'; Fn = { Find-StartupFolderThreats } },
        @{ Name = '바탕화면·시작메뉴·작업표시줄 바로가기'; Fn = { Find-ShortcutThreats } },
        @{ Name = '브라우저 정책·외부 확장'; Fn = { Find-PolicyHijack } },
        @{ Name = 'hosts 파일'; Fn = { Find-HostsThreats } },
        @{ Name = '프록시·DNS'; Fn = { Find-NetworkThreats } },
        @{ Name = 'WMI 숨은 자동실행'; Fn = { Find-WmiThreats } },
        @{ Name = '실행 가로채기·링크 처리기'; Fn = { Find-IfeoAndHandlerThreats } },
        @{ Name = '서비스'; Fn = { Find-ServiceThreats } },
        @{ Name = '알려진 광고 프로그램'; Fn = { Find-KnownAdware } },
        @{ Name = '설치된 프로그램(광고형 앱)'; Fn = { Find-PupPrograms } },
        @{ Name = 'Windows 보안 상태'; Fn = { Find-DefenderStatus } },
        @{ Name = '실행 중인 브라우저'; Fn = { Find-RunningBrowserThreats } }
    )
    $all = @()
    foreach ($s in $steps) {
        Write-Step "$($s.Name) 검사 중..."
        try { $all += @(& $s.Fn) } catch { Write-Line "    (검사 오류: $($_.Exception.Message))" 'DarkGray' }
    }
    foreach ($b in (Get-InstalledBrowsers)) {
        Write-Step "$($b.Label) 브라우저(알림·확장·설정) 검사 중..."
        try {
            if ($b.Kind -eq 'Chromium') { $all += @(Find-ChromiumThreats $b); $all += @(Find-AdWindowTraces $b) } else { $all += @(Find-FirefoxThreats $b) }
        } catch { Write-Line "    (검사 오류: $($_.Exception.Message))" 'DarkGray' }
    }
    $all = @($all | Where-Object { $_ } | Where-Object { -not (Test-Allowed $_.Location) })
    return @($all | Sort-Object @{ Expression = { $Script:SevRank[$_.Severity] }; Descending = $true }, Category, Title)
}

# ───────────────────────────── 치료(백업·되돌리기) ─────────────────────────────
function New-FixSession([string]$Prefix = 'clean') {
    $id = '{0}_{1}' -f $Prefix, (Get-Date -Format 'yyyyMMdd_HHmmss')
    $dir = Join-Path $Script:QuarantineDir $id
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    return [pscustomobject]@{ Id = $id; Dir = $dir; Items = (New-Object System.Collections.ArrayList); Counter = 0 }
}
function Save-FixSession($S) {
    $json = ConvertTo-Json -InputObject @($S.Items) -Depth 6
    [IO.File]::WriteAllText((Join-Path $S.Dir 'manifest.json'), $json, (New-Object Text.UTF8Encoding $false))
}
function Add-Undo($S, [hashtable]$H) { [void]$S.Items.Add($H); Save-FixSession $S }
function Get-NextName($S, [string]$Prefix, [string]$Ext) { $S.Counter++; return (Join-Path $S.Dir ('{0}_{1:D3}{2}' -f $Prefix, $S.Counter, $Ext)) }

function Invoke-Reg([string[]]$ArgList) {
    $p = Start-Process -FilePath "$env:WINDIR\System32\reg.exe" -ArgumentList $ArgList -Wait -PassThru -WindowStyle Hidden
    return $p.ExitCode
}
function Backup-RegKey($S, [string]$Key, [string]$Desc) {
    $file = Get-NextName $S 'reg' '.reg'
    $code = Invoke-Reg @('export', "`"$Key`"", "`"$file`"", '/y')
    if ($code -eq 0) { Add-Undo $S @{ Type = 'RegImport'; File = $file; Key = $Key; Desc = $Desc } }
    else { throw "레지스트리 백업 실패: $Key" }
}

function Set-ExtensionBlock([string]$BrowserName, [string]$Id, $S) {
    $b = $Script:Browsers | Where-Object { $_.Name -eq $BrowserName } | Select-Object -First 1
    if (-not $b) { throw "알 수 없는 브라우저: $BrowserName" }
    $isAdmin = Test-Admin
    # 1) 강제 설치 정책에서 제거
    foreach ($hive in @('HKEY_CURRENT_USER', 'HKEY_LOCAL_MACHINE')) {
        if ($hive -eq 'HKEY_LOCAL_MACHINE' -and -not $isAdmin) { continue }
        $fk = "$hive\$($b.Policy)\ExtensionInstallForcelist"
        if (Test-Path -LiteralPath "Registry::$fk") {
            $fi = Get-Item -LiteralPath "Registry::$fk"
            $hits = @($fi.GetValueNames() | Where-Object { ([string]$fi.GetValue($_)) -like "$Id*" })
            if ($hits.Count) {
                Backup-RegKey $S $fk "강제 설치 목록($Id)"
                foreach ($h in $hits) { Remove-ItemProperty -LiteralPath "Registry::$fk" -Name $h -ErrorAction Stop }
            }
        }
    }
    # 2) 외부 설치 레지스트리 삭제
    if ($b.ExtReg) {
        foreach ($root in @("HKEY_CURRENT_USER\Software\$($b.ExtReg)", "HKEY_LOCAL_MACHINE\SOFTWARE\$($b.ExtReg)", "HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\$($b.ExtReg)")) {
            if ($root -like 'HKEY_LOCAL_MACHINE*' -and -not $isAdmin) { continue }
            $ek = "$root\$Id"
            if (Test-Path -LiteralPath "Registry::$ek") {
                Backup-RegKey $S $ek "외부 확장 등록($Id)"
                Remove-Item -LiteralPath "Registry::$ek" -Recurse -Force -ErrorAction Stop
            }
        }
    }
    # 3) 차단 목록에 추가 (사용자 정책)
    $bk = "HKEY_CURRENT_USER\$($b.Policy)\ExtensionInstallBlocklist"
    $bp = "Registry::$bk"
    if (-not (Test-Path -LiteralPath $bp)) { New-Item -Path $bp -Force | Out-Null }
    $bi = Get-Item -LiteralPath $bp
    $exists = @($bi.GetValueNames() | Where-Object { [string]$bi.GetValue($_) -eq $Id })
    if (-not $exists.Count) {
        $n = 1; while ($bi.GetValueNames() -contains [string]$n) { $n++ }
        New-ItemProperty -LiteralPath $bp -Name ([string]$n) -Value $Id -PropertyType String -Force | Out-Null
        Add-Undo $S @{ Type = 'RegDeleteValue'; Key = $bk; Name = [string]$n; Desc = "확장 차단 해제($Id)" }
    }
}

# 폴더 안의 exe로 실행 중이거나, 명령줄에 폴더 경로가 들어간 프로세스(WebView2 등 자식 포함)를 종료
function Stop-FolderProcesses([string[]]$Folders) {
    $pre = @($Folders | Where-Object { $_ } | ForEach-Object { $_.TrimEnd('\') })
    if (-not $pre.Count) { return 0 }
    $n = 0
    foreach ($p in @(Get-CimInstance Win32_Process -Property ProcessId, ExecutablePath, CommandLine -ErrorAction SilentlyContinue)) {
        if ($p.ProcessId -eq $PID) { continue }
        $ep = [string]$p.ExecutablePath; $cl = [string]$p.CommandLine
        foreach ($f in $pre) {
            if ($ep.StartsWith("$f\", [StringComparison]::OrdinalIgnoreCase) -or $cl.IndexOf("$f\", [StringComparison]::OrdinalIgnoreCase) -ge 0) {
                Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue; $n++; break
            }
        }
    }
    return $n
}

function Remove-KnownAdware($F, $S) {
    $d = $F.FixData
    $folders = @($d.Folders | Where-Object { $_ })
    $null = Stop-FolderProcesses $folders
    # 1) 시작 프로그램 값
    foreach ($rv in @($d.RunValues)) {
        if (-not $rv) { continue }
        $rp = "Registry::$($rv.Key)"
        if ((Test-Path -LiteralPath $rp) -and ((Get-Item -LiteralPath $rp).GetValueNames() -contains $rv.Name)) {
            Backup-RegKey $S $rv.Key "시작 프로그램 '$($rv.Name)'"
            Remove-ItemProperty -LiteralPath $rp -Name $rv.Name -ErrorAction Stop
        }
    }
    # 2) 예약 작업
    foreach ($t in @($d.Tasks)) {
        if (-not $t) { continue }
        $xml = $null
        try { $xml = Export-ScheduledTask -TaskName $t.TaskName -TaskPath $t.TaskPath -ErrorAction Stop } catch { continue }
        $file = Get-NextName $S 'task' '.xml'
        [IO.File]::WriteAllText($file, $xml, [Text.Encoding]::Unicode)
        Stop-ScheduledTask -TaskName $t.TaskName -TaskPath $t.TaskPath -ErrorAction SilentlyContinue
        Unregister-ScheduledTask -TaskName $t.TaskName -TaskPath $t.TaskPath -Confirm:$false -ErrorAction Stop
        Add-Undo $S @{ Type = 'TaskRegister'; File = $file; TaskName = $t.TaskName; TaskPath = $t.TaskPath; Desc = "예약 작업 '$($t.TaskName)'" }
    }
    # 3) 바탕화면·시작 메뉴 바로가기
    $lnkDirs = @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs'), [Environment]::GetFolderPath('Startup'))
    foreach ($ld in $lnkDirs) {
        if (-not $ld -or -not (Test-Path -LiteralPath $ld)) { continue }
        foreach ($lnk in Get-ChildItem -LiteralPath $ld -Filter *.lnk -File -Recurse -Force -ErrorAction SilentlyContinue) {
            $sc = Read-Shortcut $lnk.FullName
            if (-not $sc) { continue }
            foreach ($fd in $folders) {
                if ($sc.Target.StartsWith("$fd\", [StringComparison]::OrdinalIgnoreCase)) {
                    $dest = Get-NextName $S 'file' ('_' + $lnk.Name + '.quarantine')
                    Move-Item -LiteralPath $lnk.FullName -Destination $dest -Force -ErrorAction Stop
                    Add-Undo $S @{ Type = 'FileMoveBack'; Original = $lnk.FullName; Backup = $dest; Desc = "바로가기 $($lnk.Name)" }
                    break
                }
            }
        }
    }
    # 4) 설치 목록(설정 > 앱)에서 제거 — 폴더를 격리하면 제거 프로그램도 함께 사라지므로
    foreach ($k in @($d.UninstallKeys)) {
        if ($k -like 'HKEY_LOCAL_MACHINE*' -and -not (Test-Admin)) { continue }
        if ($k -and (Test-Path -LiteralPath "Registry::$k")) {
            Backup-RegKey $S $k "설치 목록 항목"
            Remove-Item -LiteralPath "Registry::$k" -Recurse -Force -ErrorAction Stop
        }
    }
    # 5) 설치 폴더 격리(같은 드라이브 안 이동이라 즉시 끝남, 되돌리기로 원위치)
    $locked = @()
    foreach ($fd in $folders) {
        if (-not (Test-Path -LiteralPath $fd)) { continue }
        $dest = Get-NextName $S 'folder' ('_' + (Split-Path $fd -Leaf))
        $moved = $false
        for ($try = 0; $try -lt 3 -and -not $moved; $try++) {
            try { Move-Item -LiteralPath $fd -Destination $dest -Force -ErrorAction Stop; $moved = $true }
            catch { $null = Stop-FolderProcesses @($fd); Start-Sleep -Seconds 2 }
        }
        if ($moved) { Add-Undo $S @{ Type = 'FileMoveBack'; Original = $fd; Backup = $dest; Desc = "프로그램 폴더 $fd" } }
        else { $locked += $fd }
    }
    if ($locked.Count) { return "부분 완료: 자동 실행은 삭제했지만 사용 중인 파일 때문에 폴더를 옮기지 못함 → 재부팅 후 다시 치료하세요 ($($locked -join ', '))" }
    return $null
}

function Invoke-Fix($F, $S) {
    if (-not $F.FixType) { $F.Result = '자동 조치 없음(안내 참고)'; return }
    if ($F.NeedsAdmin -and -not (Test-Admin)) { $F.Result = '관리자 권한 필요 — 건너뜀'; return }
    $d = $F.FixData
    try {
        switch ($F.FixType) {
            'RemoveRegValue' {
                Backup-RegKey $S $d.Key $F.Title
                Remove-ItemProperty -LiteralPath "Registry::$($d.Key)" -Name $d.Name -ErrorAction Stop
            }
            'RemoveRegKey' {
                Backup-RegKey $S $d.Key $F.Title
                Remove-Item -LiteralPath "Registry::$($d.Key)" -Recurse -Force -ErrorAction Stop
            }
            'SetRegValue' {
                Backup-RegKey $S $d.Key $F.Title
                Set-ItemProperty -LiteralPath "Registry::$($d.Key)" -Name $d.Name -Value $d.Value -ErrorAction Stop
            }
            'RemoveTask' {
                $xml = Export-ScheduledTask -TaskName $d.TaskName -TaskPath $d.TaskPath -ErrorAction Stop
                $file = Get-NextName $S 'task' '.xml'
                [IO.File]::WriteAllText($file, $xml, [Text.Encoding]::Unicode)
                Unregister-ScheduledTask -TaskName $d.TaskName -TaskPath $d.TaskPath -Confirm:$false -ErrorAction Stop
                Add-Undo $S @{ Type = 'TaskRegister'; File = $file; TaskName = $d.TaskName; TaskPath = $d.TaskPath; Desc = $F.Title }
            }
            'QuarantineFile' {
                $dest = Get-NextName $S 'file' ('_' + [IO.Path]::GetFileName($d.Path) + '.quarantine')
                Move-Item -LiteralPath $d.Path -Destination $dest -Force -ErrorAction Stop
                Add-Undo $S @{ Type = 'FileMoveBack'; Original = $d.Path; Backup = $dest; Desc = $F.Title }
            }
            'StripShortcutUrl' {
                $bak = Get-NextName $S 'lnk' '.lnk.bak'
                Copy-Item -LiteralPath $d.Path -Destination $bak -Force -ErrorAction Stop
                Add-Undo $S @{ Type = 'FileCopyBack'; Original = $d.Path; Backup = $bak; Desc = $F.Title }
                $sc = $Script:Wsh.CreateShortcut($d.Path)
                $sc.Arguments = Remove-UrlArgs ([string]$sc.Arguments)
                $sc.Save()
            }
            'HostsDisableLines' {
                $hp = Join-Path $env:WINDIR 'System32\drivers\etc\hosts'
                $bak = Get-NextName $S 'hosts' '.bak'
                Copy-Item -LiteralPath $hp -Destination $bak -Force -ErrorAction Stop
                Add-Undo $S @{ Type = 'FileCopyBack'; Original = $hp; Backup = $bak; Desc = $F.Title }
                $lines = [System.Collections.Generic.List[string]]@(Get-Content -LiteralPath $hp)
                $idx = [int]$d.Line
                if ($idx -ge $lines.Count -or $lines[$idx] -ne $d.Text) { $idx = $lines.IndexOf([string]$d.Text) }
                if ($idx -lt 0) { throw 'hosts 파일 내용이 바뀌어 해당 줄을 찾지 못함' }
                $lines[$idx] = '# [PopupShield 비활성화] ' + $lines[$idx]
                [IO.File]::WriteAllLines($hp, $lines.ToArray(), (New-Object Text.UTF8Encoding $false))
                try { ipconfig /flushdns | Out-Null } catch {}
            }
            'DisableProxy' {
                $k = 'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
                $rp = "Registry::$k"
                $it = Get-Item -LiteralPath $rp
                $vals = @{}
                foreach ($n in @('ProxyEnable', 'ProxyServer', 'AutoConfigURL')) { if ($it.GetValueNames() -contains $n) { $vals[$n] = $it.GetValue($n) } }
                $file = Get-NextName $S 'proxy' '.json'
                [IO.File]::WriteAllText($file, (ConvertTo-Json $vals), (New-Object Text.UTF8Encoding $false))
                Add-Undo $S @{ Type = 'ProxyRestore'; File = $file; Desc = $F.Title }
                Set-ItemProperty -LiteralPath $rp -Name ProxyEnable -Value 0 -Type DWord
                if ($vals.ContainsKey('AutoConfigURL')) { Remove-ItemProperty -LiteralPath $rp -Name AutoConfigURL }
            }
            'RemoveWmi' {
                $file = Get-NextName $S 'wmi' '.txt'
                $c = Get-CimInstance -Namespace root\subscription -ClassName $d.Class -Filter "Name='$($d.Name -replace "'", "''")'" -ErrorAction Stop
                ($c | Format-List * | Out-String) | Set-Content -LiteralPath $file -Encoding UTF8
                Add-Undo $S @{ Type = 'Note'; File = $file; Desc = "WMI 항목 삭제 기록(복원은 수동): $($d.Name)" }
                foreach ($bd in @(Get-CimInstance -Namespace root\subscription -ClassName __FilterToConsumerBinding)) {
                    if ([string]$bd.Consumer -match [regex]::Escape($d.Name)) {
                        $fname = if ([string]$bd.Filter -match 'Name\s*=\s*"([^"]+)"') { $Matches[1] } else { $null }
                        Remove-CimInstance -InputObject $bd
                        if ($fname) { Get-CimInstance -Namespace root\subscription -ClassName __EventFilter -Filter "Name='$fname'" | Remove-CimInstance }
                    }
                }
                $c | Remove-CimInstance
            }
            'BlockNotifications' {
                $b = $Script:Browsers | Where-Object { $_.Name -eq $d.Browser } | Select-Object -First 1
                Enable-BrowserProtection $b | Out-Null
                Add-Undo $S @{ Type = 'Note'; Desc = "$($b.Label) 알림 차단 정책 적용 — 메뉴 '보호 끄기'로 해제" }
            }
            'BlockExtension' { Set-ExtensionBlock $d.Browser $d.Id $S }
            'RemoveAdware' {
                $partial = Remove-KnownAdware $F $S
                if ($partial) { $F.Result = $partial; Write-Log "치료(부분): $($F.Title) — $partial" '치료'; return }
            }
            'EnablePUA' {
                Add-Undo $S @{ Type = 'DefenderPUA'; Old = [int]$d.Old; Desc = 'Defender PUA 설정 복원' }
                Set-MpPreference -PUAProtection 1 -ErrorAction Stop
            }
            'DisableService' {
                $map = @{ Auto = 'Automatic'; Manual = 'Manual'; Disabled = 'Disabled'; Boot = 'Automatic'; System = 'Automatic' }
                Add-Undo $S @{ Type = 'ServiceStartType'; Name = $d.Name; StartType = $map[[string]$d.StartMode]; Desc = $F.Title }
                Stop-Service -Name $d.Name -Force -ErrorAction SilentlyContinue
                Set-Service -Name $d.Name -StartupType Disabled -ErrorAction Stop
            }
            'RunUninstaller' {
                if ($Script:AutoMode) { $F.Result = '자동 모드에서는 제거 프로그램을 실행하지 않음 — 직접 제거하세요'; return }
                if (-not $d.Command) { throw '제거 명령이 없음' }
                Write-Line "    제거 프로그램을 실행합니다. 화면 안내를 따라 주세요: $($d.Name)" 'Yellow'
                Start-Process -FilePath "$env:WINDIR\System32\cmd.exe" -ArgumentList "/c `"$($d.Command)`"" -Wait
            }
            default { $F.Result = '알 수 없는 조치'; return }
        }
        $F.Result = '조치 완료'
        Write-Log "치료: $($F.Title) [$($F.FixType)]" '치료'
    } catch {
        $F.Result = "실패: $($_.Exception.Message)"
        Write-Log "치료 실패: $($F.Title) — $($_.Exception.Message)" '오류'
    }
}

function Restore-FixSession([string]$Id) {
    $dir = Join-Path $Script:QuarantineDir $Id
    $mf = Join-Path $dir 'manifest.json'
    if (-not (Test-Path -LiteralPath $mf)) { Write-Line "기록을 찾을 수 없습니다: $Id" 'Red'; return }
    $items = @((Get-Content -LiteralPath $mf -Raw -Encoding UTF8 | ConvertFrom-Json) | ForEach-Object { $_ })
    [array]::Reverse($items)
    foreach ($it in $items) {
        try {
            switch ($it.Type) {
                'RegImport'      { $c = Invoke-Reg @('import', "`"$($it.File)`""); if ($c -ne 0) { throw "reg import 실패(관리자 권한 필요할 수 있음)" } }
                'RegDeleteValue' { Remove-ItemProperty -LiteralPath "Registry::$($it.Key)" -Name $it.Name -ErrorAction SilentlyContinue }
                'FileMoveBack'   { $pd = Split-Path $it.Original -Parent; if (-not (Test-Path -LiteralPath $pd)) { New-Item -ItemType Directory $pd -Force | Out-Null }; Move-Item -LiteralPath $it.Backup -Destination $it.Original -Force -ErrorAction Stop }
                'FileCopyBack'   { Copy-Item -LiteralPath $it.Backup -Destination $it.Original -Force -ErrorAction Stop }
                'TaskRegister'   { $x = [IO.File]::ReadAllText($it.File); Register-ScheduledTask -Xml $x -TaskName $it.TaskName -TaskPath $it.TaskPath -Force -ErrorAction Stop | Out-Null }
                'ProxyRestore'   {
                    $v = Get-Content -LiteralPath $it.File -Raw | ConvertFrom-Json
                    $rp = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
                    foreach ($p in $v.PSObject.Properties) { Set-ItemProperty -LiteralPath $rp -Name $p.Name -Value $p.Value }
                }
                'DefenderPUA'    { Set-MpPreference -PUAProtection $it.Old -ErrorAction Stop }
                'ServiceStartType' { Set-Service -Name $it.Name -StartupType $it.StartType -ErrorAction Stop }
                'Note'           { }
            }
            Write-Line "  ✔ 되돌림: $($it.Desc)" 'Green'
        } catch { Write-Line "  ✖ 실패: $($it.Desc) — $($_.Exception.Message)" 'Red' }
    }
    Rename-Item -LiteralPath $dir -NewName ($Id + '_restored') -ErrorAction SilentlyContinue
    Write-Log "되돌리기 완료: $Id" '복원'
}

# ───────────────────────────── 보호(재발 방지 정책) ─────────────────────────────
function Get-ProtectState {
    if (Test-Path -LiteralPath $Script:StateFile) {
        try { return @((Get-Content -LiteralPath $Script:StateFile -Raw -Encoding UTF8 | ConvertFrom-Json) | ForEach-Object { $_ }) } catch {}
    }
    return @()
}
function Save-ProtectState($State) {
    [IO.File]::WriteAllText($Script:StateFile, (ConvertTo-Json -InputObject @($State) -Depth 5), (New-Object Text.UTF8Encoding $false))
}

function Set-PolicyValue([string]$Key, [string]$Name, $Value, [string]$Kind) {
    $ps = "Registry::$Key"
    $state = @(Get-ProtectState)
    $id = "$Key|$Name"
    if (-not ($state | Where-Object { $_.Id -eq $id })) {
        $keyExisted = Test-Path -LiteralPath $ps
        $had = $false; $old = $null; $oldKind = $null
        if ($keyExisted) {
            $it = Get-Item -LiteralPath $ps
            if ($it.GetValueNames() -contains $Name) { $had = $true; $old = $it.GetValue($Name); $oldKind = $it.GetValueKind($Name).ToString() }
        }
        $state += [pscustomobject]@{ Id = $id; Key = $Key; Name = $Name; KeyExisted = $keyExisted; Had = $had; Old = $old; OldKind = $oldKind }
        Save-ProtectState $state
    }
    if (-not (Test-Path -LiteralPath $ps)) { New-Item -Path $ps -Force | Out-Null }
    New-ItemProperty -LiteralPath $ps -Name $Name -Value $Value -PropertyType $Kind -Force | Out-Null
}

function Get-TrustedNotificationSites($B) {
    $res = @()
    if ($B.Kind -ne 'Chromium' -or -not (Test-Path -LiteralPath $B.UserData)) { return $res }
    foreach ($prof in Get-ChildItem -LiteralPath $B.UserData -Directory -ErrorAction SilentlyContinue) {
        $prefs = Read-JsonFile (Join-Path $prof.FullName 'Preferences')
        $ex = Get-JsonPath $prefs @('profile', 'content_settings', 'exceptions', 'notifications')
        if (-not ($ex -is [System.Collections.IDictionary])) { continue }
        foreach ($k in $ex.Keys) {
            $v = $ex[$k]
            if (-not ($v -is [System.Collections.IDictionary] -and $v.ContainsKey('setting') -and [int]$v['setting'] -eq 1)) { continue }
            $h = Get-UrlHost $k
            # 공용 목록(KnownGoodHosts) 중 대형 포털·메일만 자동 유지 — ac.kr 같은 넓은 도메인은 제외
            if ($h -match '(?i)(^|\.)(google\.com|naver\.com|daum\.net|kakao\.com|microsoft\.com|live\.com|office\.com|outlook\.com)$' -or (Test-Allowed $h)) {
                $res += "https://$h"
            }
        }
    }
    return @($res | Select-Object -Unique)
}

function Enable-BrowserProtection($B, [switch]$Dns) {
    $k = "HKEY_CURRENT_USER\$($B.Policy)"
    $applied = @()
    if ($B.Kind -eq 'Chromium') {
        Set-PolicyValue $k 'DefaultNotificationsSetting' 2 'DWord'; $applied += '사이트 알림(푸시 광고) 전체 차단'
        Set-PolicyValue $k 'AbusiveExperienceInterventionEnforce' 1 'DWord'; $applied += '악성 광고 사이트 차단 강제'
        Set-PolicyValue $k 'AdsSettingForIntrusiveAdsSites' 2 'DWord'; $applied += '과도한 광고 사이트의 광고 차단'
        if ($B.Name -eq 'Edge') {
            Set-PolicyValue $k 'SmartScreenEnabled' 1 'DWord'
            Set-PolicyValue $k 'SmartScreenPuaEnabled' 1 'DWord'; $applied += 'SmartScreen·광고형 앱 다운로드 차단'
            Set-PolicyValue $k 'EdgeShoppingAssistantEnabled' 0 'DWord'
            Set-PolicyValue $k 'ShowRecommendationsEnabled' 0 'DWord'; $applied += '엣지 쇼핑·추천 팝업 끄기'
        }
        # 예외: notify_allow.txt + 이미 알림을 허용해 둔 '신뢰 사이트'(구글·네이버 등)는 계속 허용
        $keep = @(Get-TrustedNotificationSites $B)
        $allow = @(@(Get-NotifyAllowList) + $keep | Where-Object { $_ } | Select-Object -Unique)
        $ak = "$k\NotificationsAllowedForUrls"
        for ($i = 0; $i -lt $allow.Count; $i++) { Set-PolicyValue $ak ([string]($i + 1)) $allow[$i] 'String' }
        if ($allow.Count) { $applied += "알림 허용 유지 $($allow.Count)개($($allow -join ', '))" }
        if ($Dns) {
            Set-PolicyValue $k 'DnsOverHttpsMode' 'automatic' 'String'
            Set-PolicyValue $k 'DnsOverHttpsTemplates' $Script:DohTemplate 'String'; $applied += '광고차단 보안 DNS(AdGuard DoH)'
        }
        # 광고 중계 주소 차단(URLBlocklist) — 기존 항목 뒤에 이어 붙이고, 이미 있는 주소는 건너뜀
        $bk = "$k\URLBlocklist"; $bp = "Registry::$bk"
        $have = @(); $max = 0
        if (Test-Path -LiteralPath $bp) {
            $bi = Get-Item -LiteralPath $bp
            foreach ($n in $bi.GetValueNames()) { $have += [string]$bi.GetValue($n); if ($n -match '^\d+$' -and [int]$n -gt $max) { $max = [int]$n } }
        }
        $added = 0
        foreach ($dom in (Get-BlockDomains)) {
            if ($have -contains $dom) { continue }
            $max++; Set-PolicyValue $bk ([string]$max) $dom 'String'; $added++
        }
        $applied += "광고 중계 주소 차단 $(@($have).Count + $added)개"
    } elseif ($B.Kind -eq 'Firefox') {
        Set-PolicyValue "$k\Permissions\Notifications" 'BlockNewRequests' 1 'DWord'; $applied += '새 알림 요청 차단'
        Set-PolicyValue "$k\PopupBlocking" 'Default' 1 'DWord'; $applied += '팝업 차단'
        if ($Dns) {
            Set-PolicyValue "$k\DNSOverHTTPS" 'Enabled' 1 'DWord'
            Set-PolicyValue "$k\DNSOverHTTPS" 'ProviderURL' $Script:DohTemplate 'String'
            Set-PolicyValue "$k\DNSOverHTTPS" 'Fallback' 1 'DWord'; $applied += '광고차단 보안 DNS(AdGuard DoH)'
        }
    }
    return $applied
}

# hosts 파일에 광고 중계 주소 차단 구역을 둔다(표시 줄 사이만 이 도구가 관리).
$Script:HostsPath  = Join-Path $env:WINDIR 'System32\drivers\etc\hosts'
$Script:HostsBegin = '# >>> PopupShield ad-redirect block (managed automatically) >>>'
$Script:HostsEnd   = '# <<< PopupShield ad-redirect block <<<'

function Get-HostsLinesWithoutBlock {
    $lines = @()
    if (Test-Path -LiteralPath $Script:HostsPath) { $lines = @([IO.File]::ReadAllLines($Script:HostsPath)) }
    $res = New-Object System.Collections.Generic.List[string]
    $in = $false
    foreach ($l in $lines) {
        if ($l -eq $Script:HostsBegin) { $in = $true; continue }
        if ($l -eq $Script:HostsEnd) { $in = $false; continue }
        if (-not $in) { $res.Add($l) }
    }
    while ($res.Count -and -not $res[$res.Count - 1].Trim()) { $res.RemoveAt($res.Count - 1) }
    return ,$res   # 쉼표: PowerShell이 List를 배열로 풀어 버리지 않게
}

function Test-HostsAdBlock {
    if (-not (Test-Path -LiteralPath $Script:HostsPath)) { return $false }
    return (@([IO.File]::ReadAllLines($Script:HostsPath)) -contains $Script:HostsBegin)
}

function Set-HostsAdBlock {
    $res = Get-HostsLinesWithoutBlock
    $res.Add(''); $res.Add($Script:HostsBegin)
    foreach ($d in (Get-BlockDomains)) { $res.Add("0.0.0.0 $d"); $res.Add("0.0.0.0 www.$d") }
    $res.Add($Script:HostsEnd)
    [IO.File]::WriteAllLines($Script:HostsPath, $res.ToArray(), (New-Object Text.UTF8Encoding $false))
    try { ipconfig /flushdns | Out-Null } catch {}
}

function Remove-HostsAdBlock {
    if (-not (Test-HostsAdBlock)) { return }
    $res = Get-HostsLinesWithoutBlock
    [IO.File]::WriteAllLines($Script:HostsPath, $res.ToArray(), (New-Object Text.UTF8Encoding $false))
    try { ipconfig /flushdns | Out-Null } catch {}
}

function Invoke-Protect([switch]$Dns) {
    Write-Line ''
    Write-Line '■ 재발 방지 보호를 켭니다' 'Cyan'
    foreach ($b in (Get-InstalledBrowsers)) {
        $a = Enable-BrowserProtection $b -Dns:$Dns
        Write-Line ("  ✔ {0}: {1}" -f $b.Label, ($a -join ', ')) 'Green'
    }
    if (Test-Admin) {
        try {
            Set-HostsAdBlock
            $state = @(Get-ProtectState)
            if (-not ($state | Where-Object { $_.Id -eq 'Hosts|AdBlock' })) {
                $state += [pscustomobject]@{ Id = 'Hosts|AdBlock'; Key = 'Hosts'; Name = 'AdBlock'; Had = $false; Old = $null }
                Save-ProtectState $state
            }
            Write-Line ("  ✔ hosts 파일: 광고 중계 주소 {0}개 차단(모든 브라우저·프로그램에 적용)" -f @(Get-BlockDomains).Count) 'Green'
        } catch { Write-Line "  - hosts 파일 차단 건너뜀($($_.Exception.Message)) — 백신이 hosts 수정을 막고 있을 수 있습니다" 'DarkGray' }
    } else {
        Write-Line '  - hosts 파일 차단(모든 프로그램 적용)은 관리자 권한에서 켜집니다' 'DarkGray'
    }
    if (Test-Admin) {
        try {
            $mp = Get-MpPreference -ErrorAction Stop
            $state = @(Get-ProtectState)
            if (-not ($state | Where-Object { $_.Id -eq 'Defender|PUAProtection' })) {
                $state += [pscustomobject]@{ Id = 'Defender|PUAProtection'; Key = 'Defender'; Name = 'PUAProtection'; Had = $true; Old = [int]$mp.PUAProtection }
                Save-ProtectState $state
            }
            Set-MpPreference -PUAProtection 1 -ErrorAction Stop
            Write-Line '  ✔ Windows 보안: 광고형 앱(PUA) 설치 차단 켜짐' 'Green'
        } catch { Write-Line '  - Windows 보안 PUA 설정 건너뜀(다른 백신 사용 중이거나 변조 방지 설정)' 'DarkGray' }
    } else {
        Write-Line '  - Windows 보안 PUA 차단은 관리자 권한에서 켜집니다' 'DarkGray'
    }
    Write-Line '  ※ 브라우저를 완전히 닫았다가 다시 열면 적용됩니다. ("조직에서 관리" 문구가 보이는 것은 정상)' 'Yellow'
    Write-Log "보호 켜기 (DNS=$([bool]$Dns))" '보호'
}

function Invoke-Unprotect {
    $state = @(Get-ProtectState)
    if (-not $state.Count) { Write-Line '  켜진 보호 정책이 없습니다.' 'Gray'; return }
    $keysCreated = @()
    $keep = @()
    foreach ($s in $state) {
        try {
            if ($s.Id -eq 'Hosts|AdBlock') {
                if (Test-Admin) { Remove-HostsAdBlock; Write-Line '  ✔ hosts 파일의 광고 중계 주소 차단 구역 삭제' 'Green' }
                else { Write-Line '  - hosts 파일 차단 해제는 관리자 권한 필요(다음에 관리자로 9번 실행)' 'DarkGray'; $keep += $s }
                continue
            }
            if ($s.Id -eq 'Defender|PUAProtection') {
                if (Test-Admin) { Set-MpPreference -PUAProtection ([int]$s.Old) -ErrorAction Stop } else { Write-Line '  - Defender 설정 복원은 관리자 권한 필요' 'DarkGray'; continue }
            } else {
                $ps = "Registry::$($s.Key)"
                if ($s.Had) {
                    $kind = if ($s.OldKind) { $s.OldKind } else { 'String' }
                    New-ItemProperty -LiteralPath $ps -Name $s.Name -Value $s.Old -PropertyType $kind -Force | Out-Null
                } elseif (Test-Path -LiteralPath $ps) {
                    Remove-ItemProperty -LiteralPath $ps -Name $s.Name -ErrorAction SilentlyContinue
                }
                if (-not $s.KeyExisted) { $keysCreated += $s.Key }
            }
        } catch { Write-Line "  ✖ $($s.Id): $($_.Exception.Message)" 'Red' }
    }
    foreach ($k in ($keysCreated | Select-Object -Unique | Sort-Object Length -Descending)) {
        $ps = "Registry::$k"
        if (Test-Path -LiteralPath $ps) {
            $it = Get-Item -LiteralPath $ps
            if ($it.ValueCount -eq 0 -and $it.SubKeyCount -eq 0) { Remove-Item -LiteralPath $ps -Force -ErrorAction SilentlyContinue }
        }
    }
    if ($keep.Count) { Save-ProtectState $keep } else { Remove-Item -LiteralPath $Script:StateFile -Force -ErrorAction SilentlyContinue }
    Write-Line '  ✔ 보호 정책을 원래대로 되돌렸습니다. (브라우저 재시작 후 적용)' 'Green'
    Write-Log '보호 끄기' '보호'
}

# ───────────────────────────── 실시간 감시 ─────────────────────────────
function Install-Guard {
    New-Item -ItemType Directory -Path $Script:GuardDir -Force | Out-Null
    $dst = Join-Path $Script:GuardDir 'PopupShield.ps1'
    if ($Script:ScriptPath -ne $dst) {
        Copy-Item -LiteralPath $Script:ScriptPath -Destination $dst -Force
        foreach ($f in @('allowlist.txt', 'notify_allow.txt', 'block_domains.txt')) {
            $src = Join-Path $Script:ToolDir $f
            if (Test-Path -LiteralPath $src) { Copy-Item -LiteralPath $src -Destination (Join-Path $Script:GuardDir $f) -Force }
        }
    }
    # 이전 버전 감시가 돌고 있으면 끄고 새 버전으로 다시 시작
    $old = Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match 'PopupShield' -and $_.CommandLine -match 'Monitor' -and $_.ProcessId -ne $PID }
    foreach ($p in @($old)) { Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue }
    $ps = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $psArgs = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$dst`" -Mode Monitor"
    $conhost = Join-Path $env:WINDIR 'System32\conhost.exe'
    if ([Environment]::OSVersion.Version.Build -ge 22000 -and (Test-Path $conhost)) { $exe = $conhost; $arg = "--headless `"$ps`" $psArgs" }
    else { $exe = $ps; $arg = $psArgs }

    $ok = $false
    try {
        $user = "$env:USERDOMAIN\$env:USERNAME"
        $action = New-ScheduledTaskAction -Execute $exe -Argument $arg
        $trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
        $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew -StartWhenAvailable
        $principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
        Register-ScheduledTask -TaskName $Script:GuardTaskName -Action $action -Trigger $trigger -Settings $settings -Principal $principal `
            -Description '광고팝업차단기: 광고 사이트를 몰래 여는 프로그램을 실시간으로 감시·차단합니다.' -Force -ErrorAction Stop | Out-Null
        Start-ScheduledTask -TaskName $Script:GuardTaskName -ErrorAction SilentlyContinue
        $ok = $true
        Write-Line '  ✔ 실시간 감시를 설치했습니다(로그온할 때마다 자동 실행, 작업 표시줄 오른쪽에 방패 아이콘).' 'Green'
    } catch {
        Write-Line "  - 예약 작업 등록 실패($($_.Exception.Message)) → 시작 프로그램으로 등록합니다." 'DarkGray'
    }
    if (-not $ok) {
        $rk = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run'
        New-ItemProperty -LiteralPath $rk -Name $Script:GuardRunName -Value "`"$exe`" $arg" -PropertyType String -Force | Out-Null
        Start-Process -FilePath $exe -ArgumentList $arg -WindowStyle Hidden
        Write-Line '  ✔ 실시간 감시를 시작 프로그램으로 설치했습니다.' 'Green'
    }
    Write-Log '실시간 감시 설치' '감시'
}

function Remove-Guard {
    try { Unregister-ScheduledTask -TaskName $Script:GuardTaskName -Confirm:$false -ErrorAction Stop; Write-Line '  ✔ 감시 예약 작업 삭제' 'Green' } catch {}
    Remove-ItemProperty -LiteralPath 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run' -Name $Script:GuardRunName -ErrorAction SilentlyContinue
    $procs = Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match 'PopupShield' -and $_.CommandLine -match 'Monitor' }
    foreach ($p in $procs) { Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue }
    Write-Line '  ✔ 실시간 감시를 껐습니다.' 'Green'
    Write-Log '실시간 감시 제거' '감시'
}

function Start-Monitor {
    $created = $false
    $mutex = New-Object System.Threading.Mutex($true, 'Local\PopupShieldGuardMonitor', [ref]$created)
    if (-not $created) { return }
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    $Script:StopMonitor = $false
    $Script:MonLog = Join-Path $Script:LogDir ("guard_{0}.log" -f (Get-Date -Format 'yyyyMM'))
    $tray = New-Object System.Windows.Forms.NotifyIcon
    $tray.Icon = [System.Drawing.SystemIcons]::Shield
    $tray.Text = '광고팝업차단기 - 실시간 감시 중'
    $tray.Visible = $true
    $menu = New-Object System.Windows.Forms.ContextMenuStrip
    $mi1 = $menu.Items.Add('감시 기록 보기'); $mi1.add_Click({ if (Test-Path -LiteralPath $Script:MonLog) { Start-Process notepad.exe -ArgumentList "`"$Script:MonLog`"" } })
    $mi2 = $menu.Items.Add('격리·보고서 폴더 열기'); $mi2.add_Click({ Start-Process explorer.exe -ArgumentList "`"$Script:DataRoot`"" })
    $mi3 = $menu.Items.Add('이번 로그온 동안 감시 종료'); $mi3.add_Click({ $Script:StopMonitor = $true })
    $tray.ContextMenuStrip = $menu

    function Write-MonLog([string]$t, [string]$lv = '정보') {
        try { Add-Content -LiteralPath $Script:MonLog -Value ("{0} [{1}] {2}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $lv, $t) -Encoding UTF8 } catch {}
    }
    function Show-Alert([string]$t, [string]$m, [string]$icon = 'Warning') {
        try { $tray.BalloonTipTitle = $t; $tray.BalloonTipText = $m; $tray.BalloonTipIcon = $icon; $tray.ShowBalloonTip(8000) } catch {}
    }

    Write-MonLog '실시간 감시 시작'
    $launchers = '(?i)^(svchost|taskhostw|taskeng|wscript|cscript|mshta|rundll32|regsvr32|wmiprvse|scrcons|conhost|powershell|pwsh|cmd)\.exe$'
    $filter = "Name='chrome.exe' OR Name='msedge.exe' OR Name='whale.exe' OR Name='firefox.exe' OR Name='brave.exe' OR Name='iexplore.exe' OR Name='opera.exe'"
    $seen = New-Object 'System.Collections.Generic.HashSet[int]'
    $first = $true
    $known = @{}
    $lastPersist = [datetime]::MinValue
    $session = $null
    $lastTrace = [datetime]::MinValue
    $traceBase = @{}   # History 경로 → @{ Stamp; Total; Domains }

    while (-not $Script:StopMonitor) {
        # 0) 1분마다 브라우저 방문 기록에서 새 광고 창(광고 중계 주소)이 생겼는지 확인
        #    — 브라우저 안에서 새 탭으로 열리는 광고는 새 프로세스가 없어 1)로는 잡히지 않음
        if (((Get-Date) - $lastTrace).TotalSeconds -ge 60) {
            $lastTrace = Get-Date
            try {
                foreach ($b in (Get-InstalledBrowsers | Where-Object { $_.Kind -eq 'Chromium' })) {
                    foreach ($hf in (Get-ChromiumHistoryFiles $b)) {
                        $stamp = (Get-Item -LiteralPath $hf.Path).LastWriteTimeUtc.Ticks
                        $base = $traceBase[$hf.Path]
                        if ($base -and $base.Stamp -eq $stamp) { continue }
                        $st = Get-AdTraceStats $hf.Path
                        if (-not $st) { continue }
                        if ($base -and $st.Total -gt $base.Total) {
                            $newDoms = @($st.Domains.Keys | Where-Object { [int]$st.Domains[$_] -gt [int]$base.Domains[$_] })
                            $kind = if ($st.Program -gt $base.Program) { "PC의 광고 프로그램이 연 광고 탭 $($st.Program - $base.Program)건 포함" } else { '웹사이트 광고 클릭·팝업' }
                            $suspects = @(Find-KnownAdware | ForEach-Object { $_.FixData.Name })
                            $who = if ($suspects.Count) { "의심 프로그램: $($suspects -join ', ')" } else { '알려진 광고 프로그램은 없음' }
                            Write-MonLog ("광고 창 열림 감지 [{0} · {1}] +{2}건 / 경유: {3} / {4} / {5}" -f $b.Label, $hf.Profile, ($st.Total - $base.Total), ($newDoms -join ', '), $kind, $who) '경고'
                            Show-Alert '광고 창 열림 감지' ("경유: {0}`n{1}`n{2}" -f ($newDoms -join ', '), $kind, $who)
                        }
                        $traceBase[$hf.Path] = @{ Stamp = $stamp; Total = $st.Total; Program = $st.Program; Domains = $st.Domains }
                    }
                }
            } catch {}
        }

        # 1) 브라우저가 URL과 함께 새로 실행됐는지 — 누가 열었는지 추적
        try {
            $procs = @(Get-CimInstance Win32_Process -Filter $filter -Property ProcessId, ParentProcessId, CommandLine, Name -ErrorAction Stop)
            $alive = New-Object 'System.Collections.Generic.HashSet[int]'
            foreach ($p in $procs) {
                [void]$alive.Add([int]$p.ProcessId)
                if (-not $seen.Add([int]$p.ProcessId)) { continue }
                if ($first) { continue }
                $cl = [string]$p.CommandLine
                if ($cl -match '--type=') { continue }
                $m = [regex]::Match($cl, '(?i)https?://[^\s"]+')
                if (-not $m.Success) { continue }
                $url = $m.Value
                $chain = @(); $susp = $false; $ppid = [int]$p.ParentProcessId
                for ($i = 0; $i -lt 5 -and $ppid -gt 4; $i++) {
                    $pp = Get-CimInstance Win32_Process -Filter "ProcessId=$ppid" -Property Name, ExecutablePath, ParentProcessId, CommandLine -ErrorAction SilentlyContinue
                    if (-not $pp) { $chain += "(PID $ppid, 이미 종료)"; break }
                    $chain += "$($pp.Name) [$($pp.ExecutablePath)]"
                    if ($pp.Name -match $launchers -or [string]$pp.ExecutablePath -match '(?i)\\AppData\\Local\\Temp\\') { $susp = $true }
                    if ($pp.Name -ieq 'explorer.exe') { break }
                    $ppid = [int]$pp.ParentProcessId
                }
                if (-not $chain.Count) { $chain += '(부모 정보 없음)'; $susp = $true }
                if (Test-Allowed (Get-UrlHost $url)) { $susp = $false }
                $lv = if ($susp) { '경고' } else { '정보' }
                Write-MonLog ("{0} 이(가) {1} 을(를) 열었음 ← {2}" -f $p.Name, $url, ($chain -join ' ← ')) $lv
                if ($susp) { Show-Alert '광고 사이트 자동 열림 감지' ("{0}`n연 프로그램: {1}`n(자세한 내용: 트레이 아이콘 > 감시 기록 보기)" -f (Get-UrlHost $url), $chain[0]) }
            }
            $seen.IntersectWith($alive)
            $first = $false
        } catch {}

        # 2) 2분마다 새 자동실행(예약 작업·시작 프로그램) 감시 → 위험 항목 자동 격리
        if (((Get-Date) - $lastPersist).TotalSeconds -ge 120) {
            $lastPersist = Get-Date
            try {
                $found = @(Find-RunKeyThreats) + @(Find-StartupFolderThreats) + @(Find-TaskThreats) + @(Find-ShortcutThreats) + @(Find-KnownAdware)
                foreach ($f in ($found | Where-Object { $_ -and $_.Severity -eq 'High' })) {
                    if ($known.ContainsKey($f.Key)) { continue }
                    $known[$f.Key] = 1
                    if ($f.FixType -in @('RemoveTask', 'RemoveRegValue', 'QuarantineFile', 'StripShortcutUrl', 'RemoveAdware') -and -not ($f.NeedsAdmin -and -not (Test-Admin))) {
                        if (-not $session) { $session = New-FixSession 'guard' }
                        Invoke-Fix $f $session
                        Write-MonLog ("자동 차단: {0} → {1}" -f $f.Title, $f.Result) '차단'
                        Show-Alert '광고 프로그램 자동 차단' ("{0}`n{1}" -f $f.Title, $f.Result) 'Info'
                    } else {
                        Write-MonLog ("발견(직접 치료 필요): {0}" -f $f.Title) '경고'
                        Show-Alert '광고 원인 발견' ("{0}`n광고팝업차단기에서 '검사 + 치료'를 실행하세요." -f $f.Title)
                    }
                }
            } catch {}
        }

        for ($j = 0; $j -lt 10 -and -not $Script:StopMonitor; $j++) {
            [System.Windows.Forms.Application]::DoEvents()
            Start-Sleep -Milliseconds 200
        }
    }
    Write-MonLog '실시간 감시 종료'
    $tray.Visible = $false; $tray.Dispose()
    $mutex.ReleaseMutex()
}

# ───────────────────────────── 보고서·화면 출력 ─────────────────────────────
function HtmlEnc($s) { return [System.Net.WebUtility]::HtmlEncode([string]$s) -replace "`n", '<br>' }

function Export-Report($Findings, [string]$Kind, [string[]]$Notes) {
    $ts = Get-Date -Format 'yyyyMMdd_HHmmss'
    $path = Join-Path $Script:ReportDir "report_${Kind}_$ts.html"
    $cnt = @{ High = 0; Medium = 0; Low = 0; Info = 0 }
    foreach ($f in $Findings) { $cnt[$f.Severity]++ }
    $color = @{ High = '#d93025'; Medium = '#e8a200'; Low = '#1a73e8'; Info = '#80868b' }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append(@"
<!DOCTYPE html><html lang="ko"><head><meta charset="utf-8"><title>광고팝업차단기 보고서</title>
<style>
body{font-family:'Malgun Gothic','맑은 고딕',sans-serif;margin:0;background:#f4f6f9;color:#202124}
header{background:#1f3b63;color:#fff;padding:22px 32px}header h1{margin:0;font-size:22px}header p{margin:6px 0 0;opacity:.8;font-size:13px}
main{padding:20px 32px;max-width:1150px}
.cards{display:flex;gap:12px;margin-bottom:18px}.card{flex:1;background:#fff;border-radius:10px;padding:14px 16px;box-shadow:0 1px 3px rgba(0,0,0,.08)}
.card b{font-size:26px;display:block}.card span{font-size:13px;color:#5f6368}
table{width:100%;border-collapse:collapse;background:#fff;border-radius:10px;overflow:hidden;box-shadow:0 1px 3px rgba(0,0,0,.08);font-size:13px}
th{background:#e8edf3;text-align:left;padding:9px 10px}td{padding:9px 10px;border-top:1px solid #eceff3;vertical-align:top}
.sev{color:#fff;border-radius:12px;padding:2px 9px;font-size:12px;white-space:nowrap}
.detail{color:#5f6368;font-size:12px;margin-top:4px;word-break:break-all}.advice{color:#1a73e8;font-size:12px;margin-top:4px}
.ok{color:#188038;font-weight:bold}.fail{color:#d93025;font-weight:bold}
section{background:#fff;border-radius:10px;padding:14px 20px;margin-top:18px;box-shadow:0 1px 3px rgba(0,0,0,.08);font-size:14px;line-height:1.7}
h2{font-size:16px;margin:0 0 6px}
</style></head><body>
<header><h1>광고팝업차단기 검사 보고서</h1><p>$(Get-Date -Format 'yyyy-MM-dd HH:mm') · $env:COMPUTERNAME · 관리자 권한: $(if(Test-Admin){'예'}else{'아니오'}) · v$Script:Version</p></header><main>
<div class="cards">
<div class="card"><b style="color:$($color.High)">$($cnt.High)</b><span>위험 (광고 원인일 가능성 높음)</span></div>
<div class="card"><b style="color:$($color.Medium)">$($cnt.Medium)</b><span>주의 (확인 필요)</span></div>
<div class="card"><b style="color:$($color.Low)">$($cnt.Low)</b><span>낮음</span></div>
<div class="card"><b style="color:$($color.Info)">$($cnt.Info)</b><span>정보</span></div>
</div>
"@)
    if ($Notes) {
        [void]$sb.Append('<section><h2>수행한 작업</h2><ul>')
        foreach ($n in $Notes) { [void]$sb.Append("<li>$(HtmlEnc $n)</li>") }
        [void]$sb.Append('</ul></section><br>')
    }
    [void]$sb.Append('<table><tr><th style="width:60px">등급</th><th style="width:130px">분류</th><th>내용</th><th style="width:210px">조치</th></tr>')
    if (-not $Findings.Count) { [void]$sb.Append('<tr><td colspan="4" class="ok">광고를 띄우는 원인이 발견되지 않았습니다.</td></tr>') }
    foreach ($f in $Findings) {
        $act = if ($f.Result) {
            $cls = if ($f.Result -eq '조치 완료') { 'ok' } elseif ($f.Result -match '^실패') { 'fail' } else { '' }
            "<span class='$cls'>$(HtmlEnc $f.Result)</span>"
        } elseif ($f.FixType) { (HtmlEnc $f.FixLabel) + $(if ($f.Recommended) { ' <b>(권장)</b>' } else { '' }) + $(if ($f.NeedsAdmin) { '<br><small>관리자 권한 필요</small>' } else { '' }) } else { '안내 참고' }
        $adv = if ($f.Advice) { "<div class='advice'>💡 $(HtmlEnc $f.Advice)</div>" } else { '' }
        [void]$sb.Append("<tr><td><span class='sev' style='background:$($color[$f.Severity])'>$($Script:SevLabel[$f.Severity])</span></td><td>$(HtmlEnc $f.Category)</td><td><b>$(HtmlEnc $f.Title)</b><div class='detail'>$(HtmlEnc $f.Detail)</div>$adv</td><td>$act</td></tr>")
    }
    [void]$sb.Append(@"
</table>
<section><h2>그래도 광고가 뜬다면</h2>
<ol>
<li><b>화면 오른쪽 아래 광고 알림</b>: 브라우저 주소창에 <code>chrome://settings/content/notifications</code> (엣지: <code>edge://settings/content/notifications</code>) 입력 → '알림을 보낼 수 있음'의 모르는 사이트 삭제. (이 도구의 '보호 켜기'가 이미 전부 차단합니다.)</li>
<li><b>브라우저 설정 초기화</b>: <code>chrome://settings/reset</code> → '설정을 원래 기본값으로 복원'. 확장 프로그램이 꺼지고 시작페이지·검색엔진이 원래대로 돌아옵니다(즐겨찾기·비밀번호는 유지).</li>
<li><b>Windows 보안 전체 검사</b>: 시작 → Windows 보안 → 바이러스 및 위협 방지 → 검사 옵션 → 'Microsoft Defender 오프라인 검사'.</li>
<li><b>광고 원인 추적</b>: 실시간 감시를 켜 두면 광고 창이 뜰 때 '어떤 프로그램이 열었는지'가 감시 기록에 남습니다. 그 기록을 보고 해당 프로그램을 제거하세요.</li>
<li>모르는 사이트에서 '허용', '확인', '로봇이 아니면 허용을 누르세요' 같은 버튼을 누르지 마세요 — 알림 광고의 대표적인 수법입니다.</li>
</ol>
<p>치료한 항목은 모두 백업되어 있으며 메뉴의 '되돌리기'로 원래대로 돌릴 수 있습니다. 백업 위치: $(HtmlEnc $Script:QuarantineDir)</p>
</section></main></body></html>
"@)
    [IO.File]::WriteAllText($path, $sb.ToString(), (New-Object Text.UTF8Encoding $true))
    return $path
}

function Show-Findings($Findings) {
    Write-Line ''
    if (-not $Findings.Count) { Write-Line '  ✔ 광고를 띄우는 원인이 발견되지 않았습니다.' 'Green'; return }
    $i = 0
    foreach ($f in $Findings) {
        $i++
        if ($f.Severity -eq 'Info') { continue }
        $tag = if ($f.Recommended) { ' [권장 조치]' } else { '' }
        Write-Host ('  {0,3}. ' -f $i) -NoNewline
        Write-Host ("[{0}] " -f $Script:SevLabel[$f.Severity]) -ForegroundColor $Script:SevColor[$f.Severity] -NoNewline
        Write-Host "$($f.Title)$tag"
        $first = ($f.Detail -split "`n")[0]
        if ($first.Length -gt 140) { $first = $first.Substring(0, 140) + '…' }
        Write-Line "        $first" 'DarkGray'
    }
    $info = @($Findings | Where-Object { $_.Severity -eq 'Info' }).Count
    if ($info) { Write-Line "  (정보 항목 $info 개는 보고서에서 확인하세요)" 'DarkGray' }
}

function Export-FindingsJson($Findings, [string[]]$Notes, [string]$Report) {
    if (-not $JsonOut) { return }
    $items = @(foreach ($f in $Findings) {
        [ordered]@{ Key = $f.Key; Category = $f.Category; Severity = $f.Severity; SeverityLabel = $Script:SevLabel[$f.Severity]
                    Title = $f.Title; Detail = $f.Detail; Advice = $f.Advice; FixType = $f.FixType; FixLabel = $f.FixLabel
                    Recommended = $f.Recommended; NeedsAdmin = $f.NeedsAdmin; Result = $f.Result }
    })
    $obj = [ordered]@{ Version = $Script:Version; Time = (Get-Date -Format 's'); Admin = (Test-Admin); Report = $Report; Notes = @($Notes); Findings = $items }
    [IO.File]::WriteAllText($JsonOut, (ConvertTo-Json -InputObject $obj -Depth 5), (New-Object Text.UTF8Encoding $false))
}

function Open-Report([string]$Path) {
    Write-Line "  보고서: $Path" 'Gray'
    if (-not $NoOpen) { try { Start-Process $Path } catch {} }
}

# ───────────────────────────── 모드 실행 ─────────────────────────────
function Invoke-ScanMode {
    Write-Line ''
    Write-Line '■ 광고·팝업 원인 검사 (아무것도 바꾸지 않습니다)' 'Cyan'
    $f = Invoke-FullScan
    Show-Findings $f
    $r = Export-Report $f 'scan' @()
    Export-FindingsJson $f @() $r
    Open-Report $r
    Write-Log ("검사: 위험 {0}, 주의 {1}" -f @($f | Where-Object Severity -eq 'High').Count, @($f | Where-Object Severity -eq 'Medium').Count) '검사'
    return $f
}

function Invoke-CleanMode([switch]$Silent) {
    Write-Line ''
    Write-Line '■ 검사 + 치료' 'Cyan'
    $f = Invoke-FullScan
    Show-Findings $f
    $fixable = @($f | Where-Object { $_.FixType })
    $notes = @()
    if (-not $fixable.Count) {
        $notes += '자동으로 치료할 항목이 없었습니다.'
    } else {
        $targets = @()
        if ($FixKey) {
            $targets = @($fixable | Where-Object { $FixKey -contains $_.Key })
            if (-not $targets.Count) { $notes += '선택한 항목이 이번 검사에서 보이지 않습니다(이미 치료되었을 수 있음).' }
        } elseif ($Script:AutoMode) {
            $targets = @($fixable | Where-Object { $_.Recommended })
        } else {
            Write-Line ''
            Write-Line "  치료할 수 있는 항목 $($fixable.Count)개 (권장 $(@($fixable | Where-Object Recommended).Count)개)" 'White'
            Write-Line '   [Y] 권장 항목만 치료   [A] 하나씩 골라서 치료   [N] 치료하지 않음' 'White'
            $ans = (Read-Host '  선택').Trim().ToUpperInvariant()
            if ($ans -eq 'Y' -or $ans -eq '') { $targets = @($fixable | Where-Object { $_.Recommended }) }
            elseif ($ans -eq 'A') {
                foreach ($x in $fixable) {
                    Write-Host ("  [{0}] {1}" -f $Script:SevLabel[$x.Severity], $x.Title) -ForegroundColor $Script:SevColor[$x.Severity]
                    Write-Line "      조치: $($x.FixLabel)$(if($x.NeedsAdmin -and -not (Test-Admin)){' (관리자 권한 필요)'})" 'DarkGray'
                    $a = (Read-Host '      치료할까요? (Y/N)').Trim().ToUpperInvariant()
                    if ($a -eq 'Y') { $targets += $x }
                }
            }
        }
        if ($targets.Count) {
            $s = New-FixSession 'clean'
            foreach ($t in $targets) {
                Invoke-Fix $t $s
                $col = if ($t.Result -eq '조치 완료') { 'Green' } elseif ($t.Result -match '^실패') { 'Red' } else { 'Yellow' }
                Write-Line ("  {0} {1} → {2}" -f $(if ($t.Result -eq '조치 완료') { '✔' } else { '•' }), $t.Title, $t.Result) $col
            }
            $done = @($targets | Where-Object { $_.Result -eq '조치 완료' }).Count
            $notes += "치료 $done / $($targets.Count)개 완료 (되돌리기 ID: $($s.Id))"
            if (-not $s.Items.Count) { Remove-Item -LiteralPath $s.Dir -Recurse -Force -ErrorAction SilentlyContinue }
            $needAdmin = @($targets | Where-Object { $_.Result -match '관리자' }).Count
            if ($needAdmin) { $notes += "관리자 권한이 필요해 건너뛴 항목 $needAdmin 개 — '실행.bat'으로 관리자 실행 후 다시 치료하세요." }
        } else { $notes += '선택된 치료 항목이 없습니다.' }
    }
    foreach ($n in $notes) { Write-Line "  $n" 'White' }
    $r = Export-Report $f 'clean' $notes
    Export-FindingsJson $f $notes $r
    if (-not $Silent) { Open-Report $r }
    return [pscustomobject]@{ Findings = $f; Notes = $notes; Report = $r }
}

function Invoke-AllMode {
    Write-Line ''
    Write-Line '■ 원클릭 전체 조치: 검사·치료 → 보호 켜기 → 실시간 감시 설치' 'Cyan'
    $Script:AutoMode = $true
    $res = Invoke-CleanMode -Silent
    Invoke-Protect -Dns:$SafeDns
    Install-Guard
    $notes = @($res.Notes) + @('브라우저 알림 광고 차단·악성 광고 차단 정책 적용', '실시간 감시 설치(로그온 시 자동 실행)')
    try {
        Start-MpScan -ScanType QuickScan -AsJob -ErrorAction Stop | Out-Null
        $notes += 'Windows 보안 빠른 검사를 백그라운드로 시작함'
        Write-Line '  ✔ Windows 보안 빠른 검사를 백그라운드에서 시작했습니다.' 'Green'
    } catch {}
    $r = Export-Report $res.Findings 'all' $notes
    Export-FindingsJson $res.Findings $notes $r
    Open-Report $r
    Write-Line ''
    Write-Line '  완료! 브라우저를 모두 닫았다가 다시 열어 주세요.' 'Green'
}

function Show-Status {
    Write-Line ''
    Write-Line '■ 현재 상태' 'Cyan'
    Write-Line ("  관리자 권한: {0}" -f $(if (Test-Admin) { '예' } else { '아니오' }))
    foreach ($b in (Get-InstalledBrowsers)) {
        $k = "Registry::HKEY_CURRENT_USER\$($b.Policy)"
        $on = $false
        if (Test-Path -LiteralPath $k) {
            $it = Get-Item -LiteralPath $k
            if ($b.Kind -eq 'Chromium') { $on = ($it.GetValue('DefaultNotificationsSetting') -eq 2) }
            else { $on = Test-Path -LiteralPath "$k\Permissions\Notifications" }
        }
        Write-Line ("  {0} 알림 광고 차단: {1}" -f $b.Label, $(if ($on) { '켜짐 ✔' } else { '꺼짐' })) $(if ($on) { 'Green' } else { 'Yellow' })
        if ($b.Kind -eq 'Chromium') {
            $ub = "$k\URLBlocklist"; $cnt = 0
            if (Test-Path -LiteralPath $ub) { $vals = @((Get-Item -LiteralPath $ub).GetValueNames() | ForEach-Object { [string](Get-Item -LiteralPath $ub).GetValue($_) }); $cnt = @(Get-BlockDomains | Where-Object { $vals -contains $_ }).Count }
            Write-Line ("  {0} 광고 중계 주소 차단: {1}" -f $b.Label, $(if ($cnt) { "켜짐 ✔ ($cnt 개)" } else { '꺼짐' })) $(if ($cnt) { 'Green' } else { 'Yellow' })
        }
    }
    $hb = Test-HostsAdBlock
    Write-Line ("  hosts 광고 중계 주소 차단(모든 프로그램): {0}" -f $(if ($hb) { '켜짐 ✔' } else { '꺼짐 (관리자 권한으로 보호 켜기)' })) $(if ($hb) { 'Green' } else { 'Yellow' })
    $adw = @(Find-KnownAdware)
    if ($adw.Count) { Write-Line ("  ⚠ 알려진 광고 프로그램 설치됨: {0} → 메뉴 3 '검사 + 치료'" -f (@($adw | ForEach-Object { $_.FixData.Name }) -join ', ')) 'Red' }
    else { Write-Line '  알려진 광고 프로그램: 없음 ✔' 'Green' }
    $t = Get-ScheduledTask -TaskName $Script:GuardTaskName -ErrorAction SilentlyContinue
    $run = Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match 'PopupShield' -and $_.CommandLine -match 'Monitor' }
    $g = if ($t) { "설치됨($($t.State))" } elseif ((Get-Item -LiteralPath 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run').GetValueNames() -contains $Script:GuardRunName) { '설치됨(시작 프로그램)' } else { '미설치' }
    Write-Line ("  실시간 감시: {0} / 실행 중: {1}" -f $g, $(if ($run) { '예 ✔' } else { '아니오' })) $(if ($run) { 'Green' } else { 'Yellow' })
    try { $mp = Get-MpPreference -ErrorAction Stop; Write-Line ("  Windows 보안 PUA 차단: {0}" -f $(if ([int]$mp.PUAProtection -eq 1) { '켜짐 ✔' } else { '꺼짐' })) } catch {}
    $last = Get-ChildItem -LiteralPath $Script:ReportDir -Filter *.html -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($last) { Write-Line "  마지막 보고서: $($last.LastWriteTime.ToString('yyyy-MM-dd HH:mm')) ($($last.Name))" }
    $gl = Get-ChildItem -LiteralPath $Script:LogDir -Filter 'guard_*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($gl) {
        $warn = @(Get-Content -LiteralPath $gl.FullName -Encoding UTF8 | Where-Object { $_ -match '\[(경고|차단)\]' } | Select-Object -Last 5)
        if ($warn.Count) { Write-Line '  최근 감시 경고:' 'Yellow'; foreach ($w in $warn) { Write-Line "    $w" 'Yellow' } }
    }
}

function Invoke-RestoreMode {
    $sessions = @(Get-ChildItem -LiteralPath $Script:QuarantineDir -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch '_restored$' -and (Test-Path -LiteralPath (Join-Path $_.FullName 'manifest.json')) } | Sort-Object Name -Descending)
    if ($RestoreId) { Restore-FixSession $RestoreId; return }
    if (-not $sessions.Count) { Write-Line '  되돌릴 치료 기록이 없습니다.' 'Gray'; return }
    Write-Line ''
    Write-Line '■ 되돌릴 치료 기록' 'Cyan'
    for ($i = 0; $i -lt $sessions.Count; $i++) {
        $items = @((Get-Content -LiteralPath (Join-Path $sessions[$i].FullName 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json) | ForEach-Object { $_ })
        Write-Line ("  {0}. {1}  ({2}개 항목)" -f ($i + 1), $sessions[$i].Name, $items.Count)
        foreach ($it in $items) { Write-Line "       - $($it.Desc)" 'DarkGray' }
    }
    $a = Read-Host '  되돌릴 번호(취소: Enter)'
    if ($a -match '^\d+$' -and [int]$a -ge 1 -and [int]$a -le $sessions.Count) { Restore-FixSession $sessions[[int]$a - 1].Name }
}

function Restart-Elevated([string]$ModeArg = 'Menu') {
    $argList = "-NoProfile -ExecutionPolicy Bypass -File `"$Script:ScriptPath`" -Mode $ModeArg"
    try { Start-Process powershell.exe -Verb RunAs -ArgumentList $argList -ErrorAction Stop; return $true }
    catch { Write-Line '  관리자 권한 실행이 취소되었습니다.' 'Yellow'; return $false }
}

function Show-Menu {
    while ($true) {
        Clear-Host
        Write-Line '╔══════════════════════════════════════════════════════╗' 'Cyan'
        Write-Line "║   광고팝업차단기 (PopupShield) v$Script:Version                  ║" 'Cyan'
        Write-Line '║   저절로 뜨는 광고·이상한 사이트의 원인을 찾아 막습니다  ║' 'Cyan'
        Write-Line '╚══════════════════════════════════════════════════════╝' 'Cyan'
        if (-not (Test-Admin)) { Write-Line '  ※ 일반 권한으로 실행 중 — R 을 누르면 관리자 권한으로 다시 실행(치료 범위 확대)' 'Yellow' }
        Write-Line ''
        Write-Line '   1. 원클릭 전체 조치  (검사·치료 + 보호 + 실시간 감시)  ★권장' 'Green'
        Write-Line '   2. 검사만 하기       (아무것도 바꾸지 않음)'
        Write-Line '   3. 검사 + 치료       (항목 확인 후 치료)'
        Write-Line '   4. 보호 켜기         (알림 광고·악성 광고·광고 중계 주소 차단)'
        Write-Line '   5. 보호 켜기 + 광고차단 DNS (브라우저 보안 DNS로 광고 도메인 차단)'
        Write-Line '   6. 실시간 감시 설치  (광고를 여는 프로그램 추적·자동 차단)'
        Write-Line '   7. 현재 상태 보기'
        Write-Line '   8. 되돌리기          (치료한 항목 복원)'
        Write-Line '   9. 보호 끄기 / 감시 제거'
        Write-Line '   L. 감시 기록·보고서 폴더 열기'
        Write-Line '   0. 종료'
        Write-Line ''
        $c = (Read-Host '  번호를 선택하세요').Trim().ToUpperInvariant()
        switch ($c) {
            '1' { Invoke-AllMode }
            '2' { Invoke-ScanMode | Out-Null }
            '3' { Invoke-CleanMode | Out-Null }
            '4' { Invoke-Protect }
            '5' { Invoke-Protect -Dns }
            '6' { Install-Guard }
            '7' { Show-Status }
            '8' { Invoke-RestoreMode }
            '9' { Invoke-Unprotect; Remove-Guard }
            'L' { Start-Process explorer.exe -ArgumentList "`"$Script:DataRoot`"" }
            'R' { if (Restart-Elevated) { return } }
            '0' { return }
            default { continue }
        }
        Write-Line ''
        Read-Host '  계속하려면 Enter' | Out-Null
    }
}

switch ($Mode) {
    'Menu'         { Show-Menu }
    'Scan'         { Invoke-ScanMode | Out-Null }
    'Clean'        { Invoke-CleanMode | Out-Null }
    'Protect'      { Invoke-Protect -Dns:$SafeDns }
    'Unprotect'    { Invoke-Unprotect }
    'Restore'      { Invoke-RestoreMode }
    'Monitor'      { Start-Monitor }
    'InstallGuard' { Install-Guard }
    'RemoveGuard'  { Remove-Guard }
    'Status'       { Show-Status }
    'All'          { Invoke-AllMode }
}
