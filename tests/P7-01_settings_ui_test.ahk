#Requires AutoHotkey v2.0

; ============================================================
; P7-01 SETTINGS UI & GLOBAL CONFIG PERSISTENCE TESTS
; ============================================================

Test_P7_01_SaveGlobalConfig() {
    baseDir := A_Temp "\devdeck_p7_01_" A_TickCount
    DirCreate(baseDir)
    cfgPath := baseDir "\config.json"

    ; Seed with unknown key to verify preservation
    FileAppend('{"custom_user_flag": 42, "modules": {"ports": {"extra": "keep"}}}', cfgPath, "UTF-8")

    updates := Map(
        "shell", "pwsh",
        "theme", "dark",
        "modules", Map(
            "ports", Map("enabled", true, "hotkey", "^!+p"),
            "docpeek", Map("enabled", false, "hotkey", "^!d")
        )
    )
    ok := SettingsUI.SaveGlobalConfig(updates, cfgPath)
    Assert.True(ok, "SaveGlobalConfig should succeed")

    reloaded := Config.ReadFile(cfgPath)
    Assert.Equal(42, reloaded["custom_user_flag"], "Unknown keys must be preserved")
    Assert.Equal("pwsh", reloaded["shell"])
    Assert.Equal("dark", reloaded["theme"])
    Assert.Equal("keep", reloaded["modules"]["ports"]["extra"], "Existing module keys must be preserved")
    Assert.Equal("^!+p", reloaded["modules"]["ports"]["hotkey"])
    Assert.True(!reloaded["modules"]["docpeek"]["enabled"])

    try DirDelete(baseDir, true)
}

Test("P7-01: SettingsUI SaveGlobalConfig preserves unknown keys & updates modules", Test_P7_01_SaveGlobalConfig)
