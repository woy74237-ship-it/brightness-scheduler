# 輝度スケジューラのビルド（Windows 標準の .NET Framework 4.x の csc.exe を使用）
$ErrorActionPreference = 'Stop'
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) { throw "csc.exe が見つかりません: $csc" }

$out = Join-Path $PSScriptRoot 'bin'
$assets = Join-Path $PSScriptRoot 'assets'
New-Item -ItemType Directory -Force $out | Out-Null

# Store 版の自動起動（スタートアップ タスク）に使う Windows Runtime の定義。Windows 10 / 11 に標準で入っている
$winmd = Join-Path $env:WINDIR 'System32\WinMetadata'
$runtime = Join-Path $env:WINDIR 'Microsoft.NET\assembly\GAC_MSIL\System.Runtime\v4.0_4.0.0.0__b03f5f7f11d50a3a\System.Runtime.dll'
foreach ($f in "$winmd\Windows.ApplicationModel.winmd", "$winmd\Windows.Foundation.winmd", $runtime) {
    if (-not (Test-Path $f)) { throw "ビルドに必要なファイルが見つかりません: $f" }
}

# /win32icon: exe ファイルのアイコン、/resource: トレイ・ウィンドウ用に同じアイコンを埋め込み
& $csc /nologo /target:winexe /codepage:65001 /optimize+ `
    "/out:$out\BrightnessScheduler.exe" `
    "/win32icon:$assets\app.ico" "/win32manifest:$assets\app.manifest" `
    "/resource:$assets\app.ico,BrightnessScheduler.app.ico" `
    /r:System.Windows.Forms.dll /r:System.Drawing.dll /r:System.Runtime.Serialization.dll /r:System.Core.dll /r:System.Management.dll `
    "/r:$winmd\Windows.ApplicationModel.winmd" "/r:$winmd\Windows.Foundation.winmd" "/r:$runtime" `
    (Get-ChildItem (Join-Path $PSScriptRoot 'src') -Filter *.cs).FullName
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Write-Host "ビルド完了: $out\BrightnessScheduler.exe"
