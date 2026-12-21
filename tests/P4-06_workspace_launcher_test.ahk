#Requires AutoHotkey v2.0

; ============================================================
; P4-06 WORKSPACE LAUNCHER & PLACEMENT TESTS
; ============================================================

Test_P4_06_StringBuilders() {
    wtCmd := WorkspaceLauncher.BuildWtCommand([
        {action: "new-tab", cwd: "C:\proj", title: "Dev", command: "pwsh -NoExit -Command npm run dev"},
        {action: "split-pane", orientation: "V", cwd: "C:\proj\api", command: "pwsh -NoExit -Command air"}
    ])
    Assert.True(InStr(wtCmd, "wt.exe new-tab") > 0, "Should start with wt.exe new-tab")
    Assert.True(InStr(wtCmd, '-d "C:\proj"') > 0, "Should include cwd for tab 1")
    Assert.True(InStr(wtCmd, '; split-pane -V -d "C:\proj\api"') > 0, "Should include split-pane -V")

    brCmd := WorkspaceLauncher.BuildBrowserCommand(["http://localhost:3000", "http://localhost:8080"], "msedge.exe")
    Assert.Equal('"msedge.exe" "http://localhost:3000" "http://localhost:8080"', brCmd)

    ; Dry-run step execution & fault isolation
    steps := [
        {type: "terminal", command: "npm run dev", cwd: "C:\proj", delay: 0, wait: "", place: ""},
        {type: "editor", path: "C:\proj", command: "", cwd: "", delay: 0, wait: "", place: ""},
        {type: "docker", command: "docker compose up -d", path: "", url: "", cwd: "C:\proj", delay: 0, wait: "", place: ""}
    ]
    res := WorkspaceLauncher.ExecuteSteps(steps, "C:\proj", true)
    Assert.Equal(3, res.Length, "Dry run should process all 3 steps")
    Assert.Equal("ok", res[1].status)
    Assert.True(InStr(res[2].cmd, 'code "C:\proj"') > 0, "Editor command should target project path")
    Assert.Equal("docker compose up -d", res[3].cmd)
}

Test_P4_06_SnapshotDoesNotMatchOldWindow() {
    snap := WorkspaceLauncher.SnapshotWindows()
    ; Every currently existing window is in snap, so WaitForNewWindow with 150ms timeout returns 0
    hwnd := WorkspaceLauncher.WaitForNewWindow(snap, {exe: "explorer.exe"}, 150)
    Assert.Equal(0, hwnd, "WaitForNewWindow must ignore windows present in pre-launch snapshot")
}

Test("P4-06: Workspace wt/browser string builders & dry-run", Test_P4_06_StringBuilders)
Test("P4-06: WaitForNewWindow ignores pre-launch snapshot", Test_P4_06_SnapshotDoesNotMatchOldWindow)
