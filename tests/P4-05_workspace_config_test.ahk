#Requires AutoHotkey v2.0

; ============================================================
; P4-05 WORKSPACE MODEL, VALIDATION & GEOMETRY TESTS
; ============================================================

Test_P4_05_Validation() {
    valid := Map(
        "steps", [
            Map("type", "terminal", "cwd", "C:\proj", "command", "npm run dev", "place", Map("monitor", "primary", "zone", "left-half")),
            Map("type", "editor", "path", "C:\proj", "wait", Map("exe", "Code.exe", "timeoutMs", 8000), "place", Map("monitor", "right", "zone", Map("x", 50, "y", 0, "w", 50, "h", 100))),
            Map("type", "url", "url", "http://localhost:3000", "delay", 500)
        ]
    )
    res := WorkspaceConfig.Validate(valid)
    Assert.True(res.ok, "Valid workspace config should pass validation")
    Assert.Equal(3, res.steps.Length, "Should normalize 3 steps")
    Assert.Equal("left-half", res.steps[1].place.zone)

    invalid := Map(
        "steps", [
            Map("type", "bogus"),
            Map("type", "run"),
            Map("type", "editor", "path", "C:\proj", "wait", Map("timeoutMs", 1000), "place", Map("zone", "invalid-zone"))
        ]
    )
    resBad := WorkspaceConfig.Validate(invalid)
    Assert.True(!resBad.ok, "Invalid workspace config should fail validation")
    Assert.True(resBad.errors.Length >= 4, "Should report helpful errors for invalid type, missing command, empty wait, invalid zone")
}

Test_P4_05_GeometryAndMonitors() {
    monitors := [
        {index: 1, isPrimary: false, name: "DELL-LEFT", work: {left: -1920, top: 0, right: 0, bottom: 1040}},
        {index: 2, isPrimary: true, name: "LG-PRIMARY", work: {left: 0, top: 0, right: 2560, bottom: 1400}},
        {index: 3, isPrimary: false, name: "ASUS-RIGHT", work: {left: 2560, top: 0, right: 4480, bottom: 1040}}
    ]

    Assert.Equal(2, WorkspaceConfig.SelectMonitor(monitors, "primary").index)
    Assert.Equal(1, WorkspaceConfig.SelectMonitor(monitors, "left").index)
    Assert.Equal(3, WorkspaceConfig.SelectMonitor(monitors, "right").index)
    Assert.Equal(3, WorkspaceConfig.SelectMonitor(monitors, "asus").index)
    Assert.Equal(2, WorkspaceConfig.SelectMonitor(monitors, 99).index, "Out-of-range monitor index should fall back to primary")

    wr := monitors[2].work
    rLeft := WorkspaceConfig.ZoneToRect(wr, "left-half")
    Assert.Equal(0, rLeft.x)
    Assert.Equal(1280, rLeft.w)
    Assert.Equal(1400, rLeft.h)

    rRight := WorkspaceConfig.ZoneToRect(wr, "right-half")
    Assert.Equal(1280, rRight.x)
    Assert.Equal(1280, rRight.w)

    rPct := WorkspaceConfig.ZoneToRect(wr, {x: 25, y: 50, w: 50, h: 50})
    Assert.Equal(640, rPct.x)
    Assert.Equal(700, rPct.y)
    Assert.Equal(1280, rPct.w)
    Assert.Equal(700, rPct.h)
}

Test("P4-05: Workspace schema validation", Test_P4_05_Validation)
Test("P4-05: Workspace monitor selection & zone-to-rect geometry", Test_P4_05_GeometryAndMonitors)
