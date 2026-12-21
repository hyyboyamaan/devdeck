#Requires AutoHotkey v2.0

; ============================================================
; P7-02 DISTRIBUTION, PORTABLE MODE & AUTOSTART TESTS
; ============================================================

Test_P7_02_PortableAndOptInUpdate() {
    baseDir := A_Temp "\devdeck_p7_02_" A_TickCount
    DirCreate(baseDir)

    ; Non-portable by default
    Assert.True(!Dist.IsPortable(baseDir), "Empty dir should not be portable")
    Assert.True(InStr(Dist.ResolveConfigPath(baseDir), "AppData") > 0 || InStr(Dist.ResolveConfigPath(baseDir), A_AppData) > 0)

    ; Portable when portable.flag exists
    FileAppend("", baseDir "\portable.flag", "UTF-8")
    Assert.True(Dist.IsPortable(baseDir), "Dir with portable.flag should be portable")
    Assert.Equal(baseDir "\config.json", Dist.ResolveConfigPath(baseDir))

    ; Autostart command formatting
    cmd := Dist.AutostartCommand("C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe", "C:\DevDeck\devdeck.ahk")
    Assert.Equal('"C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" "C:\DevDeck\devdeck.ahk"', cmd)

    ; Opt-in only update check (off by default)
    updOff := Dist.CheckUpdate("1.0.0", Map())
    Assert.True(!updOff.checked && !updOff.optIn && !updOff.available, "Update check must stay off by default")

    try DirDelete(baseDir, true)
}

Test("P7-02: Dist portable mode, autostart command & opt-in update check", Test_P7_02_PortableAndOptInUpdate)
