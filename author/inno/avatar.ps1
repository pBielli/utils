# Round pBielli avatar (the GitHub profile picture) for installers.
# Usage:  . .\author\avatar.ps1 ; $img = Get-PBielliAvatar -Size 256   # System.Drawing.Bitmap or $null
#         Add-PBielliAvatar -Bmp 'wizard.bmp' -CenterX 113 -CenterY 568 -Radius 24 -Background '#0B1220'
#         New-PBielliSmallBmp -Path 'author\pbielli-small-55.bmp' -Size 55
# Needs Windows (System.Drawing). Downloads https://github.com/pBielli.png at build time; returns $null when offline,
# so callers keep their old picture instead of failing the build.
Add-Type -AssemblyName System.Drawing

function Get-PBielliAvatar([int]$Size = 256) {
    try {
        $tmp = Join-Path ([IO.Path]::GetTempPath()) "pbielli-avatar-$Size.png"
        Invoke-WebRequest "https://github.com/pBielli.png?size=$([Math]::Max($Size, 256))" -OutFile $tmp -UseBasicParsing -TimeoutSec 20
        $src = [System.Drawing.Image]::FromFile($tmp)
        try {
            $out = New-Object System.Drawing.Bitmap $Size, $Size, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
            $g = [System.Drawing.Graphics]::FromImage($out)
            $g.SmoothingMode = 'AntiAlias'; $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'
            $g.Clear([System.Drawing.Color]::Transparent)
            $path = New-Object System.Drawing.Drawing2D.GraphicsPath
            $path.AddEllipse(0, 0, $Size - 1, $Size - 1)
            $g.SetClip($path)
            $side = [Math]::Min($src.Width, $src.Height)
            $g.DrawImage($src, (New-Object System.Drawing.Rectangle 0, 0, $Size, $Size), [int](($src.Width - $side) / 2), [int](($src.Height - $side) / 2), $side, $side, 'Pixel')
            $g.Dispose()
            return $out
        } finally { $src.Dispose() }
    } catch {
        Write-Warning "pBielli avatar not downloaded ($($_.Exception.Message)); keeping the previous picture."
        return $null
    }
}

# Paints the round avatar onto an existing BMP (e.g. the wizard picture), covering what was there.
function Add-PBielliAvatar([string]$Bmp, [int]$CenterX, [int]$CenterY, [int]$Radius, [string]$Background = '#0B1220', [int]$Cover = 0) {
    $av = Get-PBielliAvatar ($Radius * 4)
    if (-not $av) { return $false }
    $bytes = [IO.File]::ReadAllBytes($Bmp)
    $ms = New-Object IO.MemoryStream (, $bytes)
    $img = New-Object System.Drawing.Bitmap $ms
    $g = [System.Drawing.Graphics]::FromImage($img)
    $g.SmoothingMode = 'AntiAlias'; $g.InterpolationMode = 'HighQualityBicubic'
    if ($Cover -gt 0) {
        $b = New-Object System.Drawing.SolidBrush ([System.Drawing.ColorTranslator]::FromHtml($Background))
        $g.FillRectangle($b, $CenterX - $Cover, $CenterY - $Cover, 2 * $Cover, 2 * $Cover); $b.Dispose()
    }
    $g.DrawImage($av, $CenterX - $Radius, $CenterY - $Radius, 2 * $Radius, 2 * $Radius)
    $g.Dispose(); $av.Dispose()
    $img.Save($Bmp, [System.Drawing.Imaging.ImageFormat]::Bmp)
    $img.Dispose(); $ms.Dispose()
    return $true
}

# Small square installer picture: round avatar on white (Inno's top-right header).
function New-PBielliSmallBmp([string]$Path, [int]$Size) {
    $av = Get-PBielliAvatar ($Size * 4)
    if (-not $av) { return $false }
    $img = New-Object System.Drawing.Bitmap $Size, $Size, ([System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $g = [System.Drawing.Graphics]::FromImage($img)
    $g.SmoothingMode = 'AntiAlias'; $g.InterpolationMode = 'HighQualityBicubic'
    $g.Clear([System.Drawing.Color]::White)
    $g.DrawImage($av, 1, 1, $Size - 2, $Size - 2)
    $g.Dispose(); $av.Dispose()
    $img.Save($Path, [System.Drawing.Imaging.ImageFormat]::Bmp); $img.Dispose()
    return $true
}
