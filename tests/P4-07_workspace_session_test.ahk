#Requires AutoHotkey v2.0

; ============================================================
; P4-07 WORKSPACE SESSION CAPTURE & PERSISTENCE TESTS
; ============================================================

Test_P4_07_CaptureAndPersistence() {
    baseDir := A_Temp "\devdeck_p4_07_" A_TickCount
    DirCreate(baseDir)

    ; Seed .devdeck.json with unrelated key to verify preservation
    FileAppend('{"custom_key": "keep_me"}', baseDir "\.devdeck.json", "UTF-8")

    ; 1. Rect -> % zone roundtrip
    pct := WorkspaceSession.RectToZonePct({x: 960, y: 0, w: 960, h: 1040}, {left: 0, top: 0, right: 1920, bottom: 1040})
    Assert.Equal(50, pct["x"])
    Assert.Equal(0, pct["y"])
    Assert.Equal(50, pct["w"])
    Assert.Equal(100, pct["h"])

    ; 2. Build steps from captured windows & save to .devdeck.json
    captured := [
        {hwnd: 101, exe: "Code.exe", class: "Chrome_WidgetWin_1", title: "proj - VS Code", monitor: 1, rectPct: pct},
        {hwnd: 102, exe: "WindowsTerminal.exe", class: "CASCADIA_HOSTING_WINDOW_CLASS", title: "pwsh", monitor: 1, rectPct: Map("x", 0, "y", 0, "w", 50, "h", 100)}
    ]
    steps := WorkspaceSession.BuildStepsFromCapture(captured, baseDir)
    Assert.Equal(2, steps.Length)
    Assert.Equal("editor", steps[1]["type"])
    Assert.Equal("terminal", steps[2]["type"])

    ok := WorkspaceSession.SaveToDevDeckJson(baseDir, steps)
    Assert.True(ok, "SaveToDevDeckJson should succeed")

    ; Reload & verify preservation + validation
    raw := Config.ReadFile(baseDir "\.devdeck.json")
    Assert.Equal("keep_me", raw["custom_key"], "Existing keys in .devdeck.json must be preserved")
    loaded := WorkspaceConfig.LoadFromProject(baseDir)
    Assert.True(loaded.ok, "Saved workspace config should validate cleanly")
    Assert.Equal(2, loaded.steps.Length)

    ; 3. Recent workspaces persistence
    histPath := baseDir "\history.json"
    WorkspaceSession.RecordRecent("C:\projA", "default", histPath)
    WorkspaceSession.RecordRecent("C:\projB", "api", histPath)
    WorkspaceSession.RecordRecent("C:\projA", "default", histPath)
    recent := WorkspaceSession.GetRecent(histPath)
    Assert.Equal(2, recent.Length, "Recent workspaces should deduplicate entries")
    Assert.Equal("C:\projA", recent[1]["root"], "Most recently recorded project should be first")

    ; 4. TrackLaunched + CloseLaunched on a real Gui window
    g := Gui()
    g.Show("w200 h100 Hide")
    g.Show("NoActivate")
    WorkspaceSession.TrackLaunched(g.Hwnd)
    closed := WorkspaceSession.CloseLaunched()
    Assert.Equal(1, closed, "CloseLaunched should close tracked window")

    try DirDelete(baseDir, true)
}

Test("P4-07: Workspace capture, .devdeck.json persistence, recent & close", Test_P4_07_CaptureAndPersistence)
