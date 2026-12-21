
#Requires AutoHotkey v2.0

; ============================================================
; P0-04 Exec Module Tests
; ============================================================
; Tests: Capture, Spawn, output handling, timeout, Unicode.
;
; harness.ahk is included by run.ahk before this file.
; Named functions are used for AHK 2.0.34 compatibility.

#Include "..\core\Exec.ahk"

; ------------------------------------------------------------
; 1. BASIC CAPTURE TESTS
; ------------------------------------------------------------

Test_Exec_ExitCode() {
    result := Exec.Capture("cmd /c exit 42")

    Assert.Equal(
        42,
        result.exitCode,
        "Capture returns the process exit code"
    )
}

Test_Exec_Stdout() {
    result := Exec.Capture("cmd /c echo hello world")

    Assert.True(
        InStr(result.stdout, "hello world") > 0,
        "Capture records stdout"
    )
}

Test_Exec_Stderr() {
    result := Exec.Capture(
        'powershell -NoProfile -Command "Write-Error `"err`""'
    )

    Assert.True(
        InStr(result.stderr, "err") > 0,
        "Capture records stderr separately"
    )
}

; ------------------------------------------------------------
; 2. LARGE OUTPUT TEST
; ------------------------------------------------------------

Test_Exec_LargeOutput() {
    expectedLength := 1100000

    cmd := 'powershell -NoProfile -Command "[Console]::Write([string]::new([char]120, 1100000))"'

    result := Exec.Capture(cmd)

    Assert.Equal(
        0,
        result.exitCode,
        "Large output command succeeds"
    )

    Assert.Equal(
        expectedLength,
        StrLen(result.stdout),
        "Capture preserves output larger than 1 MB"
    )
}

; ------------------------------------------------------------
; 3. TIMEOUT TEST
; ------------------------------------------------------------

Test_Exec_Timeout() {
    result := Exec.Capture(
        "cmd /c ping -n 10 127.0.0.1",
        {timeoutMs: 500}
    )

    Assert.True(
        result.timedOut,
        "Capture reports timeout"
    )
}

; ------------------------------------------------------------
; 4. UNICODE TEST
; ------------------------------------------------------------

Test_Exec_Unicode() {
    result := Exec.Capture(
        'powershell -NoProfile -Command "[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new(); [Console]::WriteLine([char]::ConvertFromUtf32(0x1F600) + [char]::ConvertFromUtf32(0x4E2D) + [char]::ConvertFromUtf32(0x6587))"'
    )

    Assert.True(
        InStr(result.stdout, "😀") > 0,
        "Capture preserves supplementary Unicode characters"
    )

    Assert.True(
        InStr(result.stdout, "中文") > 0,
        "Capture preserves CJK characters"
    )

    Assert.Equal(
        0,
        result.exitCode,
        "Unicode command succeeds"
    )
}

; ------------------------------------------------------------
; 5. CWD OPTION TEST
; ------------------------------------------------------------

Test_Exec_Cwd() {
    result := Exec.Capture(
        "cmd /c echo %CD%",
        {cwd: A_Desktop}
    )

    Assert.True(
        InStr(result.stdout, A_Desktop) > 0,
        "Capture respects the working directory"
    )
}

; ------------------------------------------------------------
; 6. SPAWN TEST
; ------------------------------------------------------------

Test_Exec_Spawn() {
    pid := Exec.Spawn(
        "cmd /c ping -n 2 127.0.0.1"
    )

    Assert.True(
        pid > 0,
        "Spawn returns a valid process ID"
    )
}

; ------------------------------------------------------------
; 7. ENV, STDIN, AND QUOTED ARGUMENTS TESTS
; ------------------------------------------------------------

Test_Exec_Env() {
    env := Map("DEVDECK_TEST_VAR", "env_ok_42")
    result := Exec.Capture(
        "cmd /c echo %DEVDECK_TEST_VAR%",
        {env: env}
    )

    Assert.Equal(0, result.exitCode, "Env command succeeds")
    Assert.True(
        InStr(result.stdout, "env_ok_42") > 0,
        "Capture passes environment variables"
    )
}

Test_Exec_Stdin() {
    result := Exec.Capture(
        'powershell -NoProfile -Command "[Console]::Write([Console]::In.ReadToEnd())"',
        {stdin: "hello stdin"}
    )

    Assert.Equal(0, result.exitCode, "Stdin command succeeds")
    Assert.Equal(
        "hello stdin",
        result.stdout,
        "Capture passes stdin without trailing NUL"
    )
}

Test_Exec_QuotedSpaces() {
    result := Exec.Capture(
        'powershell -NoProfile -Command "Write-Output `'arg with   spaces`'"'
    )

    Assert.Equal(0, result.exitCode, "Quoted spaces command succeeds")
    Assert.True(
        InStr(result.stdout, "arg with   spaces") > 0,
        "Capture preserves arguments with quoted spaces"
    )
}

; ------------------------------------------------------------
; REGISTRATION
; ------------------------------------------------------------

Test("P0-04 Exec exit code", Test_Exec_ExitCode)
Test("P0-04 Exec stdout", Test_Exec_Stdout)
Test("P0-04 Exec stderr", Test_Exec_Stderr)
Test("P0-04 Exec large output", Test_Exec_LargeOutput)
Test("P0-04 Exec timeout", Test_Exec_Timeout)
Test("P0-04 Exec unicode", Test_Exec_Unicode)
Test("P0-04 Exec cwd", Test_Exec_Cwd)
Test("P0-04 Exec spawn", Test_Exec_Spawn)
Test("P0-04 Exec env", Test_Exec_Env)
Test("P0-04 Exec stdin", Test_Exec_Stdin)
Test("P0-04 Exec quoted spaces", Test_Exec_QuotedSpaces)
