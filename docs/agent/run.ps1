
param(
    [int]$MaxIters = 10
)

# ============================================================
# DEVDECK - CLAUDE AUTOMATION LOOP
# ============================================================
#
# Purpose:
#   Repeatedly execute Claude using a predefined prompt.
#
# Completion signals:
#   <PROMISE>COMPLETE</PROMISE>
#   <PROMISE>BLOCKED</PROMISE>
#
# Exit codes:
#   0   = Successfully completed
#   1   = Blocked
#   2   = Maximum iterations exhausted
#   127 = Claude CLI invocation failure
#   Other non-zero = Claude CLI reported an error
#
# ============================================================


# ------------------------------------------------------------
# 1. VALIDATE CONFIGURATION
# ------------------------------------------------------------

if ($MaxIters -lt 1) {
    throw "MaxIters must be greater than zero."
}


# ------------------------------------------------------------
# 2. LOAD PROMPT
# ------------------------------------------------------------

$PromptPath = Join-Path $PSScriptRoot "LOOP_PROMPT.md"

if (-not (Test-Path -LiteralPath $PromptPath -PathType Leaf)) {
    throw "Missing prompt file: $PromptPath"
}

try {
    $Prompt = Get-Content -LiteralPath $PromptPath -Raw -Encoding UTF8
}
catch {
    throw "Failed to read prompt: $($_.Exception.Message)"
}


# ------------------------------------------------------------
# 3. VERIFY CLAUDE CLI
# ------------------------------------------------------------

if (-not (Get-Command "claude" -ErrorAction SilentlyContinue)) {
    Write-Error "Claude CLI was not found. Verify installation and PATH."
    exit 127
}


# ------------------------------------------------------------
# 4. MAIN EXECUTION LOOP
# ------------------------------------------------------------

for ($i = 1; $i -le $MaxIters; $i++) {

    Write-Host "`n=== Loop Iteration $i / $MaxIters ===" `
        -ForegroundColor Cyan

    $Output = ""
    $ClaudeExitCode = 0
    $InvocationFailed = $false

    # Preserve the caller's error-handling preference.

    $PreviousPreference = $ErrorActionPreference

    try {
        $ErrorActionPreference = "Continue"

        # Execute Claude and capture stdout + stderr.

        $Output = (& claude --model sonnet -p `
            --output-format text 2>&1 | Out-String)

        # Capture immediately before another native command
        # can overwrite LASTEXITCODE.

        $ClaudeExitCode = $LASTEXITCODE
    }
    catch {
        Write-Error "Claude invocation failed: $($_.Exception.Message)"
        $InvocationFailed = $true
    }
    finally {
        $ErrorActionPreference = $PreviousPreference
    }

    # Handle invocation failures.

    if ($InvocationFailed) {
        exit 127
    }

    # Display captured output.

    if ($Output) {
        Write-Host $Output
    }

    # --------------------------------------------------------
    # 5. INTERPRET EXECUTION RESULTS
    # --------------------------------------------------------

    # BLOCKED takes priority over other signals.

    if ($Output -match '<PROMISE>BLOCKED</PROMISE>') {
        Write-Host "Execution blocked." -ForegroundColor Red
        exit 1
    }

    # Detect unsuccessful CLI execution.

    if ($ClaudeExitCode -ne 0) {
        Write-Error "Claude exited with code $ClaudeExitCode."
        exit $ClaudeExitCode
    }

    # Successful completion.

    if ($Output -match '<PROMISE>COMPLETE</PROMISE>') {
        Write-Host "`nTask completed successfully." `
            -ForegroundColor Green

        exit 0
    }

    # Otherwise, continue to the next iteration.

    Write-Host "No completion signal detected. Continuing..." `
        -ForegroundColor Yellow
}


# ------------------------------------------------------------
# 6. ITERATION LIMIT REACHED
# ------------------------------------------------------------

Write-Host "`nMaximum iterations reached without completion." `
    -ForegroundColor Yellow

exit 2
