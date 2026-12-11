# Microsoft Store 版（MSIX）を作成する
#   dist\store\BrightnessScheduler-v<バージョン>.msix … Partner Center にアップロードするパッケージ
#   dist\store\layout\                               … MSIX の中身
#   dist\store\dev\                                  … -Register で開発版として登録する中身
#
# 使い方:
#   .\package-store.ps1            … MSIX を作る（makeappx.exe が必要）
#   .\package-store.ps1 -Register  … MSIX を作らずに、この PC に開発版として登録して試す（開発者モードが必要）
#
# パッケージの ID（名前・発行元）は store\identity.txt から読む。
# Partner Center でアプリ名を予約したあと、「製品 ID」のページの値を書き込むこと。
param([switch]$Register)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot

& (Join-Path $root 'build.ps1')
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# --- パッケージの ID ---
$identity = @{
    IdentityName         = 'WaltOwen.BrightnessScheduler.Dev'   # 仮の値（ローカルで試すとき用）
    Publisher            = 'CN=WaltOwenDev'
    PublisherDisplayName = 'Walt-Owen'
}
$idFile = Join-Path $root 'store\identity.txt'
if (Test-Path $idFile) {
    foreach ($line in Get-Content $idFile -Encoding utf8) {
        if ($line -match '^\s*(IdentityName|Publisher|PublisherDisplayName)\s*=\s*(.+?)\s*$') { $identity[$Matches[1]] = $Matches[2] }
    }
} elseif (-not $Register) {
    Write-Host "store\identity.txt がないため、仮の ID で作ります（Store には提出できません）。" -ForegroundColor Yellow
}

# Store のバージョンは 4 つ目の数字を 0 にする決まり（例: 1.4.1.0）
$exe = Join-Path $root 'bin\BrightnessScheduler.exe'
$v = [Version](Get-Item $exe).VersionInfo.ProductVersion
$version = '{0}.{1}.{2}.0' -f $v.Major, $v.Minor, [Math]::Max($v.Build, 0)

# --- 中身を並べる ---
$out = Join-Path $root 'dist\store'
# 開発版として登録した中身は、登録中は消せないので、MSIX 用とは別のフォルダにする
$layout = Join-Path $out $(if ($Register) { 'dev' } else { 'layout' })
if (Test-Path $layout) {
    if ($Register) { Get-AppxPackage -Name $identity.IdentityName | Remove-AppxPackage }
    Remove-Item -Recurse -Force $layout
}
New-Item -ItemType Directory -Force $layout | Out-Null
Copy-Item $exe $layout
Copy-Item -Recurse (Join-Path $root 'store\Images') $layout

$manifest = Get-Content (Join-Path $root 'store\AppxManifest.template.xml') -Raw -Encoding utf8
$values = $identity.Clone(); $values['Version'] = $version
foreach ($k in $values.Keys) { $manifest = $manifest.Replace("{$k}", [Security.SecurityElement]::Escape($values[$k])) }
if ($manifest -match '\{\w+\}') { throw "マニフェストに置き換えていない項目があります: $($Matches[0])" }
[IO.File]::WriteAllText((Join-Path $layout 'AppxManifest.xml'), $manifest, (New-Object Text.UTF8Encoding $false))

if ($Register) {
    Add-AppxPackage -Register (Join-Path $layout 'AppxManifest.xml')
    Write-Host "開発版として登録しました。スタート メニューの「輝度スケジューラ」から起動できます。"
    Write-Host "削除するとき: Get-AppxPackage -Name $($identity.IdentityName) | Remove-AppxPackage"
    exit 0
}

# --- MSIX にまとめる ---
$makeappx = Get-Command makeappx.exe -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
if (-not $makeappx) {
    $makeappx = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\*\x64\makeappx.exe", (Join-Path $root 'tools\sdk\*\bin\*\x64\makeappx.exe') -ErrorAction SilentlyContinue |
        Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $makeappx) { throw "makeappx.exe が見つかりません。Windows SDK をインストールしてください。" }

$msix = Join-Path $out "BrightnessScheduler-v$version.msix"
& $makeappx pack /o /d $layout /p $msix
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Write-Host "作成しました: $msix"
Write-Host "（Store に提出する MSIX は Microsoft が署名するので、ここでは署名しません）"
