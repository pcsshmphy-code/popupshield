<#
    웹사이트 설정 한 번에 채우기 — 받은 값만 넣으면 web\ 폴더 전체에 반영한다(여러 번 실행해도 안전).

    예) 도메인·연락처만 (사이트 공개 전). GitHub Pages면 -Domain 아이디.github.io/저장소이름
      powershell -ExecutionPolicy Bypass -File tools\configure_site.ps1 -Domain adpopup.kr -Contact help@adpopup.kr

    예) 검색 등록용 확인 코드 추가 (Search Console·네이버 서치어드바이저의 'HTML 태그' 방식에서 content 값만)
      ... -GoogleVerify abc123 -NaverVerify def456

    예) AdSense 승인 후
      ... -AdsenseClient ca-pub-1234567890123456 -AdsenseSlot 9876543210
#>
param(
    [string]$Domain,          # 예: adpopup.kr (https:// 없이)
    [string]$Contact,         # 문의 이메일 또는 문의 게시판 주소(https://...)
    [string]$AdsenseClient,   # ca-pub-로 시작
    [string]$AdsenseSlot,     # 반응형 디스플레이 광고 단위 번호
    [string]$GoogleVerify,    # google-site-verification content 값
    [string]$NaverVerify      # naver-site-verification content 값
)
$ErrorActionPreference = 'Stop'
$web = Join-Path (Split-Path $PSScriptRoot -Parent) 'web'
$utf8 = New-Object Text.UTF8Encoding $false
function Read-Text($p) { [IO.File]::ReadAllText($p, [Text.Encoding]::UTF8) }
function Save-Text($p, $t) { [IO.File]::WriteAllText($p, $t, $utf8) }
$changed = @()

# 이전 실행에서 저장한 도메인 기억(다른 값만 바꿀 때 다시 적지 않아도 되게)
$stateFile = Join-Path $PSScriptRoot 'site_config.json'
$state = @{}
if (Test-Path -LiteralPath $stateFile) { (Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $state[$_.Name] = $_.Value } }
if ($Domain) {
    $Domain = ($Domain -replace '^(?i)https?://', '').TrimEnd('/').ToLowerInvariant()
    if ($Domain -notmatch '^[a-z0-9\-]+(\.[a-z0-9\-]+)+(/[a-z0-9\-_.]+)*$') { throw "도메인 형식이 이상합니다: $Domain" }
    $state['Domain'] = $Domain
}
if ($Contact) {
    if ($Contact -match '^https://[^\s"<>]+$') { $contactHtml = "<a href=`"$Contact`">문의 게시판</a>" }
    elseif ($Contact -match '^[^@\s]+@[^@\s]+\.[^@\s]+$') { $contactHtml = "<a href=`"mailto:$Contact`">$Contact</a>" }
    else { throw "이메일 또는 https:// 주소여야 합니다: $Contact" }
}
if ($AdsenseClient -and $AdsenseClient -notmatch '^ca-pub-\d{10,20}$') { throw "AdSense 클라이언트 값은 ca-pub-숫자 형식이어야 합니다: $AdsenseClient" }
if ($AdsenseSlot -and $AdsenseSlot -notmatch '^\d{6,20}$') { throw "광고 단위 번호는 숫자여야 합니다: $AdsenseSlot" }
$Domain = $state['Domain']

$pages = @(Get-ChildItem -LiteralPath $web -Filter *.html -Recurse | Where-Object { $_.FullName -notmatch '\\download\\' })
function Get-PageUrl($file) {
    $rel = $file.FullName.Substring($web.Length).TrimStart('\').Replace('\', '/')
    if ($rel -eq 'index.html') { $rel = '' } elseif ($rel -like '*/index.html') { $rel = $rel.Substring(0, $rel.Length - 10) }
    return "https://$Domain/$rel"
}

# 1) 도메인: 표준 주소(canonical)·og:url, robots.txt, sitemap.xml 새로 쓰기
$offsite = @()
if ($Domain) {
    foreach ($p in $pages) {
        $t = Read-Text $p.FullName; $u = Get-PageUrl $p
        $tag = "<link rel=`"canonical`" href=`"$u`">"
        # 원문이 블로그 등 다른 곳에 있다고 표시한 글(canonical이 다른 사이트)은 건드리지 않음
        if ($t -match '<link rel="canonical" href="https?://(?!' + [regex]::Escape($Domain) + ')[^"]*">') { $offsite += $p.FullName; $n = $t }
        elseif ($t -match '<link rel="canonical"[^>]*>') { $n = $t -replace '<link rel="canonical"[^>]*>', $tag }
        else { $n = $t -replace '(<meta name="viewport"[^>]*>)', "`$1`n$tag" }
        if ($n -match '<meta property="og:url"[^>]*>') { $n = $n -replace '<meta property="og:url"[^>]*>', "<meta property=`"og:url`" content=`"$u`">" }
        elseif ($n -match '<meta property="og:type"') { $n = $n -replace '(<meta property="og:type"[^>]*>)', "`$1`n<meta property=`"og:url`" content=`"$u`">`n<meta property=`"og:image`" content=`"https://$Domain/assets/icon-256.png`">" }
        if ($n -ne $t) { Save-Text $p.FullName $n; $changed += $p.Name }
    }
    Save-Text (Join-Path $web 'robots.txt') "User-agent: *`nAllow: /`nSitemap: https://$Domain/sitemap.xml`n"
    $today = Get-Date -Format 'yyyy-MM-dd'
    $urls = $pages | Where-Object { $offsite -notcontains $_.FullName } | Sort-Object { (Get-PageUrl $_).Length }, FullName | ForEach-Object { "  <url><loc>$(Get-PageUrl $_)</loc><lastmod>$today</lastmod></url>" }
    Save-Text (Join-Path $web 'sitemap.xml') ("<?xml version=`"1.0`" encoding=`"UTF-8`"?>`n<urlset xmlns=`"http://www.sitemaps.org/schemas/sitemap/0.9`">`n" + ($urls -join "`n") + "`n</urlset>`n")
    $changed += 'robots.txt', 'sitemap.xml'
}

# 2) 연락처
if ($Contact) {
    $pp = Join-Path $web 'privacy.html'; $t = Read-Text $pp
    $n = $t -replace '(<span data-contact>)(<a [^>]*>[^<]*</a>|[^<]*)(</span>)', "`${1}$contactHtml`${3}"
    if ($n -ne $t) { Save-Text $pp $n; $changed += 'privacy.html' }
}

# 3) 검색 등록 확인 태그(첫 화면에만)
$ip = Join-Path $web 'index.html'
foreach ($pair in @(@('google-site-verification', $GoogleVerify), @('naver-site-verification', $NaverVerify))) {
    if (-not $pair[1]) { continue }
    $t = Read-Text $ip; $tag = "<meta name=`"$($pair[0])`" content=`"$($pair[1])`">"
    if ($t -match "<meta name=`"$($pair[0])`"[^>]*>") { $n = $t -replace "<meta name=`"$($pair[0])`"[^>]*>", $tag }
    else { $n = $t -replace '(<meta name="viewport"[^>]*>)', "`$1`n$tag" }
    if ($n -ne $t) { Save-Text $ip $n; $changed += "index.html($($pair[0]))" }
}

# 4) AdSense
if ($AdsenseClient) {
    $pub = $AdsenseClient -replace '^ca-', ''
    Save-Text (Join-Path $web 'ads.txt') "google.com, $pub, DIRECT, f08c47fec0942fa0`n"
    $aj = Join-Path $web 'assets\ads.js'; $t = Read-Text $aj
    $n = $t -replace "var ADSENSE_CLIENT = '[^']*';", "var ADSENSE_CLIENT = '$AdsenseClient';"
    if ($AdsenseSlot) { $n = $n -replace "var DEFAULT_SLOT = '[^']*';", "var DEFAULT_SLOT = '$AdsenseSlot';" }
    Save-Text $aj $n; $changed += 'ads.txt', 'ads.js'
    # 승인 심사용: AdSense가 사이트를 확인할 수 있게 모든 페이지 head에 계정 스크립트를 넣는다
    foreach ($p in $pages) {
        $t = Read-Text $p.FullName
        $tag = "<script async src=`"https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=$AdsenseClient`" crossorigin=`"anonymous`"></script>"
        if ($t -match '<script async src="https://pagead2\.googlesyndication\.com[^>]*></script>') { $n = $t -replace '<script async src="https://pagead2\.googlesyndication\.com[^>]*></script>', $tag }
        else { $n = $t -replace '(</head>)', "$tag`n`$1" }
        if ($n -ne $t) { Save-Text $p.FullName $n }
    }
}

[IO.File]::WriteAllText($stateFile, (ConvertTo-Json $state), $utf8)

# 남은 자리표시 점검
$left = @()
foreach ($f in Get-ChildItem -LiteralPath $web -Recurse -File -Include *.html, *.txt, *.xml, *.js) {
    $t = Read-Text $f.FullName
    if ($t -match 'SITE_DOMAIN') { $left += "$($f.Name): 도메인 미설정" }
    if ($t -match '\(운영자 연락처 기재\)') { $left += "$($f.Name): 연락처 미설정" }
}
Write-Host ("바뀐 파일: " + $(if ($changed) { ($changed | Select-Object -Unique) -join ', ' } else { '없음' }))
if ($left) { Write-Host '아직 남은 것:'; $left | Select-Object -Unique | ForEach-Object { Write-Host "  - $_" } } else { Write-Host '자리표시가 모두 채워졌습니다.' }
