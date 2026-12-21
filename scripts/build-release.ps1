param(
    [string]$OutDir = "dist"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$stage = Join-Path $root (Join-Path $OutDir "DevDeck-portable")

if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Path $stage -Force | Out-Null

# Copy source payload
foreach ($item in @("devdeck.ahk", "README.md", "LICENSE", "THIRD_PARTY.md", "CHANGELOG.md")) {
    $src = Join-Path $root $item
    if (Test-Path $src) { Copy-Item $src $stage }
}
foreach ($dir in @("core", "modules", "lib", "shell-integration", "docs")) {
    $src = Join-Path $root $dir
    if (Test-Path $src) { Copy-Item $src (Join-Path $stage $dir) -Recurse }
}
New-Item -ItemType File -Path (Join-Path $stage "portable.flag") -Force | Out-Null

$ahk2exe = "C:\Program Files\AutoHotkey\Compiler\Ahk2Exe.exe"
if (Test-Path $ahk2exe) {
    $exeOut = Join-Path $stage "DevDeck.exe"
    & $ahk2exe /in (Join-Path $root "devdeck.ahk") /out $exeOut /base "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe"
    Write-Output "Built $exeOut"
} else {
    Write-Output "Ahk2Exe.exe not found; staged source-based portable package in $stage"
}

$zipPath = Join-Path $root (Join-Path $OutDir "DevDeck-portable.zip")
if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
Compress-Archive -Path "$stage\*" -DestinationPath $zipPath
Write-Output "Created $zipPath"
