#Requires AutoHotkey v2.0

#Include "%A_ScriptDir%\harness.ahk"

Test_Json_Valid() {
    obj := Json_Parse('{"a": 1, "b": [2, 3], "c": {"d": true}}')
    AssertEqual(1, obj["a"], "Json_Parse must return Map with numeric value")
    AssertEqual(2, obj["b"][1], "Json_Parse array element")
    AssertEqual(1, obj["c"]["d"], "Json_Parse nested bool (keepbooltype=false)")
}

Test_Json_Jsonc() {
    ; Comments and trailing commas tolerated
    obj := Json_Parse('{`n  // a comment`n  "a": 1,`n  "b": 2,`n}`n')
    AssertEqual(1, obj["a"], "JSONC comment + trailing comma tolerated")
    AssertEqual(2, obj["b"], "JSONC second key")
}

Test_Json_Invalid() {
    ; Input that is not a JSON object/array (doesn't start with { or [) throws.
    ; The vendored parser is lenient about partial docs ({ broken -> partial Map),
    ; so the "never crash / fall back to defaults" guarantee lives in Config, not here.
    threw := false
    try {
        Json_Parse("this is not json")
    } catch {
        threw := true
    }
    Assert(threw, "Non-object JSON must throw")
    ; A well-formed object still parses to a Map.
    obj := Json_Parse('{"a": 1}')
    AssertEqual(1, obj["a"], "Well-formed object parses")
}

Test_Json_Roundtrip() {
    obj := Map("x", Map("y", 5), "z", "hello")
    text := Json_Stringify(obj)
    parsed := Json_Parse(text)
    AssertEqual(5, parsed["x"]["y"], "Roundtrip preserves nested Map")
    AssertEqual("hello", parsed["z"], "Roundtrip preserves string")
}

Test_Config_Defaults() {
    c := Config.Global()
    Assert(c.Has("theme"), "Defaults include theme")
    AssertEqual("system", c["theme"], "Default theme")
    Assert(c.Has("run_elevated"), "Defaults include run_elevated")
    AssertEqual(false, c["run_elevated"], "Default run_elevated false")
}

Test_Config_InvalidJson_NoCrash() {
    ; Point Config at a bad file, must return defaults, not crash
    path := A_Temp "\devdeck_test_bad.json"
    FileDelete(path)
    FileAppend("{ broken", path, "UTF-8")
    saved := Config.GlobalPath
    Config.GlobalPath := path
    try {
        c := Config.Global()
        AssertEqual("system", c["theme"], "Invalid JSON yields defaults")
    } finally {
        Config.GlobalPath := saved
        FileDelete(path)
    }
}

Test_Config_Merge_Precedence() {
    ; defaults < global < project
    lvlGlobal := Map("theme", "dark", "custom", 1)
    lvlProject := Map("theme", "light", "project_only", 2)
    merged := Map()
    Config.Merge(merged, Config.Defaults())
    Config.Merge(merged, lvlGlobal)
    Config.Merge(merged, lvlProject)
    AssertEqual("light", merged["theme"], "Project overrides global")
    AssertEqual(1, merged["custom"], "Unknown global key preserved")
    AssertEqual(2, merged["project_only"], "Unknown project key preserved")
}

Test_Config_DeepMerge_Nested() {
    ; nested maps merge deep, not replace
    base := Map("a", Map("x", 1, "y", 2))
    override := Map("a", Map("y", 20))
    merged := Config.DeepCopy(base)
    Config.Merge(merged, override)
    AssertEqual(1, merged["a"]["x"], "Nested key from base preserved")
    AssertEqual(20, merged["a"]["y"], "Nested key overridden")
}

Test_Log_Write() {
    ; Write and read back
    saved := Log.LogFile
    Log.LogFile := A_Temp "\devdeck_test.log"
    FileDelete(Log.LogFile)
    try {
        Log.Info("hello from test")
        content := FileRead(Log.LogFile, "UTF-8")
        Assert(InStr(content, "hello from test") > 0, "Log entry written")
        Assert(InStr(content, "[INF]") > 0, "Log level tag present")
    } finally {
        Log.LogFile := saved
        FileDelete(A_Temp "\devdeck_test.log")
    }
}

Test_Log_Rotation() {
    ; Force rotation: write past MaxBytes
    saved := Log.LogFile
    savedMax := Log.MaxBytes
    Log.LogFile := A_Temp "\devdeck_rot.log"
    Log.MaxBytes := 100
    FileDelete(Log.LogFile)
    FileDelete(Log.LogFile ".1")
    FileDelete(Log.LogFile ".2")
    FileDelete(Log.LogFile ".3")
    try {
        big := "" ; 250 chars, comfortably over MaxBytes=100
        n := 0
        while n < 25 {
            big .= "0123456789"
            n++
        }
        Log.Info(big)                 ; grows past threshold
        Log.Info("rotate trigger")    ; next write performs the rotation
        Assert(FileExist(Log.LogFile ".1"), "Rotated file .1 exists")
        size := FileGetSize(Log.LogFile)
        Assert(size < 200, "Current log is below threshold after rotation")
    } finally {
        Log.LogFile := saved
        Log.MaxBytes := savedMax
        FileDelete(Log.LogFile ".1")
        FileDelete(Log.LogFile ".2")
        FileDelete(Log.LogFile ".3")
    }
}

; Run all
Test_Json_Valid()
Test_Json_Jsonc()
Test_Json_Invalid()
Test_Json_Roundtrip()
Test_Config_Defaults()
Test_Config_InvalidJson_NoCrash()
Test_Config_Merge_Precedence()
Test_Config_DeepMerge_Nested()
Test_Log_Write()
Test_Log_Rotation()

Pass("P0-02 (Log, Json, Config)")
