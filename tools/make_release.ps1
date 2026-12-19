<#
    배포 파일 만들기
    - PopupShield.ps1의 버전을 읽어 web\download\PopupShield-<버전>.zip 을 만든다(파일 이름 UTF-8 → 한글 .bat 이름 유지).
    - app\bin\PopupShield.exe 가 있으면 함께 넣는다.
    - web\*.html 의 다운로드 링크·버전·크기·SHA-256 표시를 새 값으로 바꾼다.
    사용: powershell -ExecutionPolicy Bypass -File tools\make_release.ps1
#>
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$engine = Join-Path $root 'PopupShield.ps1'
$ver = ([regex]::Match([IO.File]::ReadAllText($engine), "\`$Script:Version\s*=\s*'([^']+)'")).Groups[1].Value
if (-not $ver) { throw 'PopupShield.ps1에서 버전을 찾지 못함' }

$stage = Join-Path $env:TEMP ("PopupShield_release_" + [guid]::NewGuid().ToString('N'))
$pkg = Join-Path $stage 'PopupShield'
New-Item -ItemType Directory -Path $pkg -Force | Out-Null
$files = @('PopupShield.ps1', '원클릭치료.bat', '실행.bat', 'README.md', 'allowlist.txt', 'notify_allow.txt', 'block_domains.txt')
foreach ($f in $files) { Copy-Item -LiteralPath (Join-Path $root $f) -Destination $pkg }
$exe = Join-Path $root 'app\bin\PopupShield.exe'
if (Test-Path -LiteralPath $exe) { Copy-Item -LiteralPath $exe -Destination $pkg; Write-Host "  + 앱 포함: $exe" }

$outDir = Join-Path $root 'web\download'
New-Item -ItemType Directory -Path $outDir -Force | Out-Null
Get-ChildItem -LiteralPath $outDir -Filter 'PopupShield-*.zip' | Remove-Item -Force
$zipName = "PopupShield-$ver.zip"
$zip = Join-Path $outDir $zipName
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::CreateFromDirectory($pkg, $zip, [IO.Compression.CompressionLevel]::Optimal, $false, [Text.Encoding]::UTF8)
Remove-Item -LiteralPath $stage -Recurse -Force

$sha = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant()
$len = (Get-Item -LiteralPath $zip).Length
$size = if ($len -ge 1MB) { '{0:N1} MB' -f ($len / 1MB) } else { '{0:N0} KB' -f ($len / 1KB) }

$utf8 = New-Object Text.UTF8Encoding $false
foreach ($h in Get-ChildItem -LiteralPath (Join-Path $root 'web') -Filter *.html -Recurse) {
    $t = [IO.File]::ReadAllText($h.FullName)
    $n = $t -replace 'download/PopupShield-[^"]+\.zip', "download/$zipName" `
            -replace '(<span data-ver>)[^<]*(</span>)', "`${1}$ver`${2}" `
            -replace '(<span data-size>)[^<]*(</span>)', "`${1}$size`${2}" `
            -replace '(<code data-sha>)[^<]*(</code>)', "`${1}$sha`${2}" `
            -replace '("softwareVersion":\s*")[^"]*(")', "`${1}$ver`${2}"
    if ($n -ne $t) { [IO.File]::WriteAllText($h.FullName, $n, $utf8); Write-Host "  갱신: $($h.Name)" }
}
[IO.File]::WriteAllText((Join-Path $outDir 'latest.json'), (ConvertTo-Json @{ version = $ver; file = $zipName; sha256 = $sha; size = $len }), $utf8)
Write-Host ''
Write-Host "완료: $zip ($size)"
Write-Host "SHA-256: $sha"
