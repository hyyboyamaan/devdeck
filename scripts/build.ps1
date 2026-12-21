param(
    [string]$Version = "0.1.0",
    [string]$Ahk2Exe = "C:\Program Files\AutoHotkey\Compiler\Ahk2Exe.exe",
    [string]$BaseExe = "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe"
)

$ErrorActionPreference = "Stop"
$RepoRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$DistDir = Join-Path $RepoRoot "dist"
$StageDir = Join-Path $DistDir "devdeck-$Version"

if (-not (Test-Path -LiteralPath $Ahk2Exe)) {
    throw "Ahk2Exe not found at: $Ahk2Exe"
}
if (-not (Test-Path -LiteralPath $BaseExe)) {
    throw "AutoHotkey64.exe base binary not found at: $BaseExe"
}

if (Test-Path -LiteralPath $StageDir) {
    Remove-Item -LiteralPath $StageDir -Recurse -Force
}
New-Item -ItemType Directory -Path $StageDir -Force | Out-Null

$OutExe = Join-Path $StageDir "devdeck.exe"
& $Ahk2Exe /in (Join-Path $RepoRoot "devdeck.ahk") /out $OutExe /base $BaseExe
if ($LASTEXITCODE -ne 0) {
    throw "Ahk2Exe failed with exit code $LASTEXITCODE"
}

Copy-Item (Join-Path $RepoRoot "README.md") $StageDir
Copy-Item (Join-Path $RepoRoot "LICENSE") $StageDir
Copy-Item (Join-Path $RepoRoot "CHANGELOG.md") $StageDir
Copy-Item (Join-Path $RepoRoot "THIRD_PARTY.md") $StageDir
Copy-Item (Join-Path $RepoRoot "shell-integration") (Join-Path $StageDir "shell-integration") -Recurse

$ZipPath = Join-Path $DistDir "devdeck-$Version-win64.zip"
if (Test-Path -LiteralPath $ZipPath) {
    Remove-Item -LiteralPath $ZipPath -Force
}
Compress-Archive -Path "$StageDir\*" -DestinationPath $ZipPath

Write-Host "Built: $ZipPath" -ForegroundColor Green
