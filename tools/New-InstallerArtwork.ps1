[CmdletBinding()]
param([Parameter(Mandatory)][string]$OutputDirectory)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$repoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
[void][IO.Directory]::CreateDirectory($OutputDirectory)

# Reuse the transparent approved Temhalo symbol and compose seamless high-DPI
# Windows 11 Light (#F3F3F3) and Dark (#202020) PNG resources for Inno Setup 6.7+.
$symbol = [Drawing.Image]::FromFile((Join-Path $repoRoot 'assets\brand\icons\app\temhalo-256.png'))

function Draw-HorizontalLockup($g, [Drawing.Image]$mark, [float]$cx, [float]$cy, [float]$markSize, [float]$fontSize, [Drawing.Color]$textColor) {
    $font = [Drawing.Font]::new('Segoe UI Semibold', $fontSize, [Drawing.FontStyle]::Regular, [Drawing.GraphicsUnit]::Pixel)
    $brush = [Drawing.SolidBrush]::new($textColor)
    try {
        $textSize = $g.MeasureString('Temhalo', $font)
        $gap = $markSize * 0.28
        $totalW = $markSize + $gap + $textSize.Width
        $startX = $cx - $totalW / 2.0
        $g.DrawImage($mark, [Drawing.RectangleF]::new($startX, $cy - $markSize / 2.0, $markSize, $markSize))
        $g.DrawString('Temhalo', $font, $brush, [float]($startX + $markSize + $gap - 3.0), [float]($cy - $textSize.Height / 2.0))
    }
    finally {
        $font.Dispose()
        $brush.Dispose()
    }
}

function New-WelcomeImage([string]$path, [bool]$dark) {
    # 328x628 (2x of 164x314) matching Inno Setup 6.7 Windows 11 wizard background.
    $w = 328; $h = 628
    $bmp = [Drawing.Bitmap]::new($w, $h, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp)
    try {
        $g.SmoothingMode = 'AntiAlias'
        $g.InterpolationMode = 'HighQualityBicubic'
        $g.CompositingQuality = 'HighQuality'
        $g.PixelOffsetMode = 'HighQuality'
        $g.TextRenderingHint = 'AntiAliasGridFit'

        $bgColor     = if ($dark) { [Drawing.ColorTranslator]::FromHtml('#202020') } else { [Drawing.ColorTranslator]::FromHtml('#F3F3F3') }
        $textPrimary = if ($dark) { [Drawing.ColorTranslator]::FromHtml('#FFFFFF') } else { [Drawing.ColorTranslator]::FromHtml('#1A1A1A') }
        $accent      = if ($dark) { [Drawing.ColorTranslator]::FromHtml('#7CE8CD') } else { [Drawing.ColorTranslator]::FromHtml('#0F9D8A') }

        $g.Clear($bgColor)
        $g.DrawImage($symbol, [Drawing.RectangleF]::new(($w - 132.0) / 2.0, 140.0, 132.0, 132.0))
        Draw-HorizontalLockup $g $symbol ($w / 2.0) 368.0 34.0 34.0 $textPrimary

        $pen = [Drawing.Pen]::new($accent, 4.0)
        try {
            $pen.StartCap = 'Round'
            $pen.EndCap = 'Round'
            $g.DrawLine($pen, [float]($w / 2.0 - 42.0), 434.0, [float]($w / 2.0 + 42.0), 434.0)
        }
        finally { $pen.Dispose() }

        $bmp.Save($path, [Drawing.Imaging.ImageFormat]::Png)
    }
    finally {
        $g.Dispose()
        $bmp.Dispose()
    }
}

function New-HeaderImage([string]$path, [bool]$dark) {
    # 276x110 horizontal lockup matching Inno Setup 6.7 widened header image.
    $w = 276; $h = 110
    $bmp = [Drawing.Bitmap]::new($w, $h, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp)
    try {
        $g.SmoothingMode = 'AntiAlias'
        $g.InterpolationMode = 'HighQualityBicubic'
        $g.CompositingQuality = 'HighQuality'
        $g.PixelOffsetMode = 'HighQuality'
        $g.TextRenderingHint = 'AntiAliasGridFit'

        $bgColor     = if ($dark) { [Drawing.ColorTranslator]::FromHtml('#202020') } else { [Drawing.ColorTranslator]::FromHtml('#F3F3F3') }
        $textPrimary = if ($dark) { [Drawing.ColorTranslator]::FromHtml('#FFFFFF') } else { [Drawing.ColorTranslator]::FromHtml('#1A1A1A') }

        $g.Clear($bgColor)
        Draw-HorizontalLockup $g $symbol ($w / 2.0) ($h / 2.0) 40.0 36.0 $textPrimary

        $bmp.Save($path, [Drawing.Imaging.ImageFormat]::Png)
    }
    finally {
        $g.Dispose()
        $bmp.Dispose()
    }
}

try {
    New-WelcomeImage (Join-Path $OutputDirectory 'welcome-dark.png')  $true
    New-WelcomeImage (Join-Path $OutputDirectory 'welcome-light.png') $false
    New-HeaderImage  (Join-Path $OutputDirectory 'header-dark.png')   $true
    New-HeaderImage  (Join-Path $OutputDirectory 'header-light.png')  $false
}
finally {
    $symbol.Dispose()
}
