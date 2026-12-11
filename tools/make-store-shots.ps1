# Microsoft Store の登録情報に載せるスクリーンショット（1920×1080）を promo\store\ に作る
# サンプルの壁紙の上に、アプリの画面（site\images のスクリーンショット）を影付きで重ねます。
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$img = Join-Path $root 'site\images'
$out = Join-Path $root 'promo\store'
New-Item -ItemType Directory -Force $out | Out-Null
Add-Type -AssemblyName System.Drawing

# スクリーンショットの外周に写った真っ黒な余白（窓の影の部分）を切り取る
function Remove-BlackEdges([System.Drawing.Bitmap]$b) {
    function IsBlack($x, $y) { $p = $b.GetPixel($x, $y); return ($p.R + $p.G + $p.B) -eq 0 }
    function Line([bool]$vertical, [int]$at) {
        $n = if ($vertical) { $b.Height } else { $b.Width }
        foreach ($t in 0.25, 0.5, 0.75) {
            $i = [int]($n * $t)
            if ($vertical) { if (-not (IsBlack $at $i)) { return $false } } elseif (-not (IsBlack $i $at)) { return $false }
        }
        return $true
    }
    $l = 0; while ($l -lt 40 -and (Line $true $l)) { $l++ }
    $r = 0; while ($r -lt 40 -and (Line $true ($b.Width - 1 - $r))) { $r++ }
    $t = 0; while ($t -lt 40 -and (Line $false $t)) { $t++ }
    $d = 0; while ($d -lt 40 -and (Line $false ($b.Height - 1 - $d))) { $d++ }
    if ($l + $r + $t + $d -eq 0) { return $b }
    $c = $b.Clone((New-Object System.Drawing.Rectangle $l, $t, ($b.Width - $l - $r), ($b.Height - $t - $d)), $b.PixelFormat)
    $b.Dispose()
    return $c
}

function New-Shot([string]$background, [string]$window, [string]$name) {
    $W = 1920; $H = 1080
    $bmp = New-Object System.Drawing.Bitmap $W, $H
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'; $g.SmoothingMode = 'AntiAlias'
    $bg = [System.Drawing.Image]::FromFile($background)
    $win = Remove-BlackEdges ([System.Drawing.Bitmap]::FromFile($window))
    try {
        # 背景を画面いっぱいに（はみ出す分は切り取る）
        $s = [Math]::Max($W / $bg.Width, $H / $bg.Height)
        $bw = $bg.Width * $s; $bh = $bg.Height * $s
        $g.DrawImage($bg, [single](($W - $bw) / 2), [single](($H - $bh) / 2), [single]$bw, [single]$bh)

        # 画面は高さ 880px まで（大きいときだけ縮める）、中央に置く
        $k = [Math]::Min(1.0, [Math]::Min(880 / $win.Height, 1600 / $win.Width))
        $ww = [int]($win.Width * $k); $wh = [int]($win.Height * $k)
        $x = [int](($W - $ww) / 2); $y = [int](($H - $wh) / 2)

        # やわらかい影（少しずつ広げた半透明の四角を重ねる）
        for ($i = 24; $i -ge 1; $i -= 2) {
            $a = [int](70 / 12)
            $brush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb($a, 0, 0, 30))
            $g.FillRectangle($brush, $x - $i, $y - $i + 12, $ww + 2 * $i, $wh + 2 * $i)
            $brush.Dispose()
        }
        $g.DrawImage($win, $x, $y, $ww, $wh)
        $path = Join-Path $out $name
        $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
        '{0}  {1}x{2}' -f $name, $W, $H
    }
    finally { $bg.Dispose(); $win.Dispose(); $g.Dispose(); $bmp.Dispose() }
}

$sky = Join-Path $out 'superhero-1920.png'
if (-not (Test-Path $sky)) { throw "背景の画像がありません。先に MakeIcon の --cover で $sky を作ってください。" }
New-Shot $sky                          (Join-Path $img 'main.png')        '1-main.png'
New-Shot (Join-Path $img 'hero.jpg')   (Join-Path $img 'edit.png')        '2-edit.png'
New-Shot $sky                          (Join-Path $img 'correction.png')  '3-correction.png'
