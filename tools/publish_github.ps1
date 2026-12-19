<#
    GitHub에 한 번에 출시 — 저장소(소스) + Releases(zip) + GitHub Pages(웹사이트)
    - 이 PC의 git에 저장된 GitHub 로그인(Git Credential Manager)을 그대로 쓴다. 따로 설치하거나 가입할 것이 없다.
    - 원본은 OneDrive 폴더에 두고, 출시용 사본(-Dest)을 만들어 그 사본만 올린다(부모 저장소와 섞이지 않게).
    - 여러 번 실행해도 안전: 있는 것은 건너뛰고 바뀐 것만 올린다. 버전을 올린 뒤 다시 실행하면 새 Release가 생긴다.

    사용: powershell -ExecutionPolicy Bypass -File tools\publish_github.ps1
          (-Repo 이름, -DryRun 은 실제로 올리지 않고 할 일만 보여 줌)
#>
param(
    [string]$Repo = 'popupshield',
    [string]$Dest = (Join-Path $env:USERPROFILE 'popupshield-release'),
    [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$root = Split-Path $PSScriptRoot -Parent
$utf8 = New-Object Text.UTF8Encoding $false
function Say($m) { Write-Host "[출시] $m" }

# 0) 버전과 배포 파일
$ver = ([regex]::Match([IO.File]::ReadAllText((Join-Path $root 'PopupShield.ps1')), "\`$Script:Version\s*=\s*'([^']+)'")).Groups[1].Value
$zipName = "PopupShield-$ver.zip"
$zip = Join-Path $root "web\download\$zipName"
if (-not (Test-Path -LiteralPath $zip)) { Say "zip이 없어 새로 만듭니다"; & (Join-Path $PSScriptRoot 'make_release.ps1') }
Say "버전 $ver, 파일 $zipName"

# 1) 저장된 GitHub 로그인 가져오기(화면에 출력하지 않음)
$credIn = [IO.Path]::GetTempFileName()
[IO.File]::WriteAllText($credIn, "protocol=https`nhost=github.com`n`n", $utf8)
$prevEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
$cred = cmd /c "git credential fill < `"$credIn`" 2>nul"
$ErrorActionPreference = $prevEap
Remove-Item -LiteralPath $credIn -Force
$token = ($cred | Where-Object { $_ -like 'password=*' } | Select-Object -First 1) -replace '^password=', ''
if (-not $token) { throw '이 PC의 git에 저장된 GitHub 로그인이 없습니다. GitHub에 한 번 push 하거나 로그인한 뒤 다시 실행하세요.' }
$H = @{ Authorization = "Bearer $token"; Accept = 'application/vnd.github+json'; 'X-GitHub-Api-Version' = '2022-11-28'; 'User-Agent' = 'popupshield-release' }
function Api($method, $path, $body) {
    $p = @{ Method = $method; Uri = "https://api.github.com$path"; Headers = $H; UseBasicParsing = $true }
    if ($null -ne $body) { $p.Body = $utf8.GetBytes((ConvertTo-Json $body -Depth 5)); $p.ContentType = 'application/json; charset=utf-8' }
    Invoke-RestMethod @p
}
function Exists($path) {
    try { Api GET $path $null | Out-Null; $true }
    catch { if ($_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 404) { $false } else { throw } }
}
$me = Api GET '/user' $null
$Owner = $me.login
# 공개 커밋에 개인 메일이 남지 않게 GitHub의 비공개용 noreply 주소를 쓴다
$authorEmail = "$($me.id)+$Owner@users.noreply.github.com"
$site = "https://$($Owner.ToLowerInvariant()).github.io/$Repo/"
Say "계정 $Owner → 저장소 $Owner/$Repo, 사이트 $site"
if ($DryRun) { Say '확인만 했습니다(-DryRun). 실제로 올리지 않았습니다.'; return }

# 2) 출시용 사본 만들기(.git은 유지, 빌드 결과물 중 exe 폴더는 제외 — exe는 zip 안에 들어 있음)
New-Item -ItemType Directory -Path $Dest -Force | Out-Null
robocopy $root $Dest /MIR /XD .git bin /XF site_config.json /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "파일 복사 실패(robocopy $LASTEXITCODE)" }
# 사이트에서 바로 받을 수 있게 zip은 저장소에 포함
[IO.File]::WriteAllText((Join-Path $Dest '.gitignore'), "app/bin/`n", $utf8)

Push-Location $Dest
try {
    if (-not (Test-Path .git)) { git init -q -b main; if ($LASTEXITCODE) { git init -q; git checkout -q -b main } }
    git config user.name $Owner
    git config user.email $authorEmail
    git config core.autocrlf false
    git add -A
    git diff --cached --quiet
    if ($LASTEXITCODE) {
        git commit -q -m "Release v$ver"
        if ($LASTEXITCODE) { throw 'git commit 실패' }
        Say '변경 사항 커밋'
    } else { Say '바뀐 파일 없음' }

    # 3) 저장소 만들기(없을 때만, 공개)
    if (-not (Exists "/repos/$Owner/$Repo")) {
        Api POST '/user/repos' @{ name = $Repo; description = '광고 팝업·광고 프로그램을 찾아 지우는 무료 Windows 도구 (PopupShield)'; homepage = $site; has_wiki = $false; private = $false } | Out-Null
        Say '저장소를 만들었습니다'
        Start-Sleep -Seconds 3
    }
    $remote = "https://github.com/$Owner/$Repo.git"
    if (git remote) { git remote set-url origin $remote } else { git remote add origin $remote }
    git push -q -u origin main
    if ($LASTEXITCODE) { throw 'git push 실패' }
    Say '소스를 올렸습니다'

    # 4) 웹사이트(GitHub Pages, Actions 방식) 켜기
    if (-not (Exists "/repos/$Owner/$Repo/pages")) {
        Api POST "/repos/$Owner/$Repo/pages" @{ build_type = 'workflow' } | Out-Null
        Say 'GitHub Pages를 켰습니다'
    }
    try { Api POST "/repos/$Owner/$Repo/actions/workflows/pages.yml/dispatches" @{ ref = 'main' } | Out-Null; Say '웹사이트 배포를 시작했습니다(1~2분)' }
    catch { Say "웹사이트 배포 시작 실패(푸시로 자동 실행될 수 있음): $($_.Exception.Message)" }

    # 5) Release 만들고 zip 올리기
    $tag = "v$ver"
    if (Exists "/repos/$Owner/$Repo/releases/tags/$tag") { $rel = Api GET "/repos/$Owner/$Repo/releases/tags/$tag" $null }
    else {
        $notesFile = Join-Path $root "docs\RELEASE_NOTES_$ver.md"
        $notes = if (Test-Path -LiteralPath $notesFile) { [IO.File]::ReadAllText($notesFile, [Text.Encoding]::UTF8) } else { "광고팝업차단기 $ver" }
        $rel = Api POST "/repos/$Owner/$Repo/releases" @{ tag_name = $tag; target_commitish = 'main'; name = "광고팝업차단기 $ver"; body = $notes }
        Say "Release $tag 를 만들었습니다"
    }
    if (-not ($rel.assets | Where-Object { $_.name -eq $zipName })) {
        Invoke-RestMethod -Method POST -Uri "https://uploads.github.com/repos/$Owner/$Repo/releases/$($rel.id)/assets?name=$zipName" `
            -Headers $H -ContentType 'application/zip' -InFile $zip -UseBasicParsing | Out-Null
        Say 'zip을 Release에 올렸습니다'
    }
    # 6) 저장소 검색용 주제(topics)
    try { Api PUT "/repos/$Owner/$Repo/topics" @{ names = @('adware-removal', 'popup-blocker', 'windows', 'powershell', 'korean', 'ad-blocker', 'malware-removal') } | Out-Null }
    catch { Say "주제 설정 실패: $($_.Exception.Message)" }
}
finally { Pop-Location }

# 7) 검색엔진 알림(IndexNow: Bing·네이버 등, 계정 불필요). web\ 에 32자리 키 파일이 있을 때만.
$keyFile = Get-ChildItem -LiteralPath (Join-Path $root 'web') -Filter *.txt | Where-Object { $_.BaseName -match '^[0-9a-f]{32}$' } | Select-Object -First 1
if ($keyFile) {
    $key = $keyFile.BaseName
    Say '사이트 배포를 기다린 뒤 검색엔진에 알립니다(최대 5분)'
    $live = $false
    for ($i = 0; $i -lt 30 -and -not $live; $i++) {
        Start-Sleep -Seconds 10
        try { $live = ((Invoke-WebRequest -Uri "$site$key.txt" -UseBasicParsing -Headers @{ 'Cache-Control' = 'no-cache' }).Content.Trim() -eq $key) } catch { }
    }
    if ($live) {
        $urls = @([regex]::Matches([IO.File]::ReadAllText((Join-Path $root 'web\sitemap.xml')), '<loc>([^<]+)</loc>') | ForEach-Object { $_.Groups[1].Value })
        $hostName = ([Uri]$site).Host
        $body = $utf8.GetBytes((ConvertTo-Json @{ host = $hostName; key = $key; keyLocation = "$site$key.txt"; urlList = $urls }))
        try {
            $r = Invoke-WebRequest -Method POST -Uri 'https://api.indexnow.org/indexnow' -Body $body -ContentType 'application/json; charset=utf-8' -UseBasicParsing
            Say "검색엔진 알림 완료: 주소 $($urls.Count)개 (응답 $($r.StatusCode))"
        } catch { Say "검색엔진 알림 실패: $($_.Exception.Message)" }
    } else { Say '사이트에 키 파일이 아직 안 보여 검색엔진 알림을 건너뜀(나중에 다시 실행하면 됨)' }
}

Write-Host ''
Write-Host "완료"
Write-Host "  웹사이트 : $site  (처음엔 1~2분 뒤 열림)"
Write-Host "  저장소   : https://github.com/$Owner/$Repo"
Write-Host "  다운로드 : https://github.com/$Owner/$Repo/releases/tag/v$ver"
