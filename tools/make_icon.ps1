# Draws the PopupShield shield icon (navy shield + gold check) at several sizes and writes app\app.ico (PNG-compressed entries).
# Usage: powershell -ExecutionPolicy Bypass -File tools\make_icon.ps1
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent
$out = Join-Path $root 'app\app.ico'
$sizes = 16, 20, 24, 32, 40, 48, 64, 128, 256

function New-IconPng([int]$s) {
    $bmp = New-Object Drawing.Bitmap $s, $s
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.PixelOffsetMode = 'HighQuality'
    $g.Clear([Drawing.Color]::Transparent)
    $k = $s / 32.0
    # shield outline (same path as web/assets/favicon.svg)
    $p = New-Object Drawing.Drawing2D.GraphicsPath
    $p.AddLine(16 * $k, 1 * $k, 29 * $k, 6.5 * $k)
    $p.AddLine(29 * $k, 6.5 * $k, 29 * $k, 15.1 * $k)
    $p.AddBezier(29 * $k, 15.1 * $k, 29 * $k, 23 * $k, 23.5 * $k, 29.1 * $k, 16 * $k, 31 * $k)
    $p.AddBezier(16 * $k, 31 * $k, 8.5 * $k, 29.1 * $k, 3 * $k, 23 * $k, 3 * $k, 15.1 * $k)
    $p.AddLine(3 * $k, 15.1 * $k, 3 * $k, 6.5 * $k)
    $p.CloseFigure()
    $g.FillPath((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(31, 59, 99))), $p)
    # check mark
    $pen = New-Object Drawing.Pen ([Drawing.Color]::FromArgb(240, 180, 41)), ([Math]::Max(1.6, 3.2 * $k))
    $pen.StartCap = 'Round'; $pen.EndCap = 'Round'; $pen.LineJoin = 'Round'
    $g.DrawLines($pen, [Drawing.PointF[]]@(
        (New-Object Drawing.PointF (10 * $k), (16.2 * $k)),
        (New-Object Drawing.PointF (14.4 * $k), (20.6 * $k)),
        (New-Object Drawing.PointF (22.4 * $k), (12.4 * $k))))
    $g.Dispose()
    $ms = New-Object IO.MemoryStream
    $bmp.Save($ms, [Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    return , $ms.ToArray()
}

$images = @(foreach ($s in $sizes) { , (New-IconPng $s) })
$fs = [IO.File]::Create($out)
$w = New-Object IO.BinaryWriter $fs
$w.Write([UInt16]0); $w.Write([UInt16]1); $w.Write([UInt16]$sizes.Count)
$offset = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) {
    $s = $sizes[$i]; $len = $images[$i].Length
    $w.Write([byte]($(if ($s -ge 256) { 0 } else { $s }))); $w.Write([byte]($(if ($s -ge 256) { 0 } else { $s })))
    $w.Write([byte]0); $w.Write([byte]0); $w.Write([UInt16]1); $w.Write([UInt16]32)
    $w.Write([UInt32]$len); $w.Write([UInt32]$offset); $offset += $len
}
foreach ($img in $images) { $w.Write($img) }
$w.Close()
# also save a 256px PNG preview for the website / store listing
[IO.File]::WriteAllBytes((Join-Path $root 'web\assets\icon-256.png'), $images[-1])
Write-Host "icon written: $out"
