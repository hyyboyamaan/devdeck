# DevDeck PowerShell prompt hook (cwd publishing + OSC 9;9)
# Install: add the following line to your PowerShell $PROFILE:
#   . "C:\path\to\devdeck\shell-integration\pwsh.ps1"

if ($global:__DevDeckPromptHooked) {
    return
}
$global:__DevDeckPromptHooked = $true

$global:__DevDeckOrigPrompt = if (Test-Path Function:\prompt) {
    Get-Content Function:\prompt
} else {
    $null
}

function global:prompt {
    try {
        if ($PWD.Provider.Name -eq 'FileSystem') {
            $cwdPath = $PWD.ProviderPath
            $dir = Join-Path $env:LOCALAPPDATA "DevDeck\cwd"
            if (-not (Test-Path -LiteralPath $dir)) {
                New-Item -ItemType Directory -Path $dir -Force | Out-Null
            }
            $target = Join-Path $dir "$PID.txt"
            $tmp = "$target.tmp"
            $ts = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
            [System.IO.File]::WriteAllText($tmp, "$cwdPath`n$ts`n", [System.Text.UTF8Encoding]::new($false))
            Move-Item -LiteralPath $tmp -Destination $target -Force

            # Windows Terminal OSC 9;9 working directory notification
            [Console]::Write("$([char]27)]9;9;`"$cwdPath`"$([char]27)\")
        }
    } catch {
        # Never break the user's prompt
    }

    if ($global:__DevDeckOrigPrompt) {
        return (& $global:__DevDeckOrigPrompt)
    }
    return "PS $($executionContext.SessionState.Path.CurrentLocation)$('>' * ($nestedPromptLevel + 1)) "
}

try {
    Register-EngineEvent -SourceIdentifier PowerShell.Exiting -Action {
        $f = Join-Path $env:LOCALAPPDATA "DevDeck\cwd\$PID.txt"
        Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue
    } | Out-Null
} catch {
}
