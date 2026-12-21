
#Requires AutoHotkey v2.0

; P0-02 integration tests: Json, Config, Log.
; Compatible with the named-function registration style.
; No external testing framework required.

; ============================================================
; JSON
; ============================================================

Test_Json_Valid() {
    obj := Json_Parse('{"a": 1, "b": [2, 3], "c": {"d": true}}')

    Assert.Equal(1, obj["a"], "Numeric value")
    Assert.Equal(2, obj["b"][1], "Array element")
    Assert.Equal(1, obj["c"]["d"], "Nested boolean becomes 1")
}

Test_Json_Jsonc() {
    obj := Json_Parse(
        '{`n  // a comment`n  "a": 1,`n  "b": 2,`n}`n'
    )

    Assert.Equal(1, obj["a"], "JSONC first key")
    Assert.Equal(2, obj["b"], "JSONC second key")
}

Throw_NonObject() {
    Json_Parse("this is not json")
}

Test_Json_Invalid() {
    Assert.Throws(
        Throw_NonObject,
        "Non-JSON input must throw"
    )

    obj := Json_Parse('{"a": 1}')
    Assert.Equal(1, obj["a"], "Valid object still parses")
}

Test_Json_Roundtrip() {
    original := Map(
        "x", Map("y", 5),
        "z", "hello"
    )

    parsed := Json_Parse(Json_Stringify(original))

    Assert.Deep(
        original,
        parsed,
        "Roundtrip preserves nested structure"
    )
}

Test_Json_StringEscaping() {
    original := "line1`nline2`tbackslash \ quote `" end"

    obj := Map("value", original)
    encoded := Json_Stringify(obj)
    parsed := Json_Parse(encoded)

    Assert.Equal(
        original,
        parsed["value"],
        "Escaped string characters survive roundtrip"
    )
}

Test_Json_NestedArrays() {
    original := Map(
        "items", [
            1,
            2,
            [3, 4],
            Map("value", 5)
        ]
    )

    parsed := Json_Parse(Json_Stringify(original))

    Assert.Deep(
        original,
        parsed,
        "Nested arrays and Maps survive roundtrip"
    )
}

Test_Json_BooleanAndNull() {
    original := Map(
        "yes", JSON.true,
        "no", JSON.false,
        "nothing", JSON.null
    )

    encoded := Json_Stringify(original)
    parsed := JSON.parse(encoded, true, true)

    Assert.True(
        parsed["yes"] == JSON.true,
        "JSON true remains a JSON boolean"
    )

    Assert.True(
        parsed["no"] == JSON.false,
        "JSON false remains a JSON boolean"
    )

    Assert.True(
        parsed["nothing"] == JSON.null,
        "JSON null remains JSON null"
    )
}

Test_Json_Unicode() {
    original := Map(
        "text", "café 日本語"
    )

    parsed := Json_Parse(Json_Stringify(original))

    Assert.Equal(
        original["text"],
        parsed["text"],
        "Unicode text survives roundtrip"
    )
}

; ============================================================
; CONFIG
; ============================================================

Test_Config_Defaults() {
    cfg := Config.Global()

    Assert.True(cfg.Has("theme"), "Theme default exists")
    Assert.Equal("system", cfg["theme"], "Default theme")
    Assert.Equal(false, cfg["run_elevated"], "Default elevation setting")
}

Test_Config_InvalidJson_NoCrash() {
    path := A_Temp "\devdeck_test_bad_" A_TickCount ".json"

    if FileExist(path)
        FileDelete(path)

    FileAppend("{ broken", path, "UTF-8")

    saved := Config.GlobalPath

    try {
        Config.GlobalPath := path

        cfg := Config.Global()

        Assert.Equal(
            "system",
            cfg["theme"],
            "Invalid JSON falls back to defaults"
        )

        Assert.True(
            cfg.Has("run_elevated"),
            "All default settings remain available"
        )
    } finally {
        Config.GlobalPath := saved

        if FileExist(path)
            FileDelete(path)
    }
}

Test_Config_Merge_Precedence() {
    merged := Map()

    Config.Merge(merged, Config.Defaults())
    Config.Merge(merged, Map(
        "theme", "dark",
        "custom", 1
    ))

    Config.Merge(merged, Map(
        "theme", "light",
        "project_only", 2
    ))

    Assert.Equal("light", merged["theme"], "Project overrides global")
    Assert.Equal(1, merged["custom"], "Unknown global key preserved")
    Assert.Equal(2, merged["project_only"], "Unknown project key preserved")
}

Test_Config_DeepMerge_Nested() {
    base := Map(
        "a", Map(
            "x", 1,
            "y", 2
        )
    )

    merged := Config.DeepCopy(base)

    Config.Merge(
        merged,
        Map("a", Map("y", 20))
    )

    Assert.Deep(
        Map("a", Map("x", 1, "y", 20)),
        merged,
        "Nested merge preserves untouched keys"
    )
}

Test_Config_ArrayReplacement() {
    base := Map(
        "items", [1, 2, 3]
    )

    Config.Merge(
        base,
        Map("items", [4, 5])
    )

    Assert.Deep(
        Map("items", [4, 5]),
        base,
        "Arrays are replaced instead of recursively merged"
    )
}

; ============================================================
; LOG
; ============================================================

Test_Log_Write() {
    path := A_Temp "\devdeck_test_" A_TickCount ".log"
    saved := Log.LogFile

    if FileExist(path)
        FileDelete(path)

    try {
        Log.LogFile := path

        Log.Info("hello from test")

        content := FileRead(path, "UTF-8")

        Assert.True(
            InStr(content, "hello from test") > 0,
            "Log message written"
        )

        Assert.True(
            InStr(content, "[INF]") > 0,
            "Log level tag present"
        )
    } finally {
        Log.LogFile := saved

        if FileExist(path)
            FileDelete(path)
    }
}

Test_Log_Rotation() {
    path := A_Temp "\devdeck_rot_" A_TickCount ".log"

    saved := Log.LogFile
    savedMax := Log.MaxBytes

    if FileExist(path)
        FileDelete(path)

    if FileExist(path ".1")
        FileDelete(path ".1")

    if FileExist(path ".2")
        FileDelete(path ".2")

    if FileExist(path ".3")
        FileDelete(path ".3")

    try {
        Log.LogFile := path
        Log.MaxBytes := 100

        big := ""

        Loop 25
            big .= "0123456789"

        Log.Info(big)
        Log.Info("rotation trigger")

        Assert.True(
            FileExist(path ".1"),
            "Rotated backup exists"
        )

        Assert.True(
            FileGetSize(path) < 200,
            "New current log is below expected size"
        )
    } finally {
        Log.LogFile := saved
        Log.MaxBytes := savedMax

        if FileExist(path)
            FileDelete(path)

        if FileExist(path ".1")
            FileDelete(path ".1")

        if FileExist(path ".2")
            FileDelete(path ".2")

        if FileExist(path ".3")
            FileDelete(path ".3")
    }
}

; ============================================================
; REGISTRATION
; ============================================================

Test("P0-02 Json valid", Test_Json_Valid)
Test("P0-02 Json jsonc", Test_Json_Jsonc)
Test("P0-02 Json invalid", Test_Json_Invalid)
Test("P0-02 Json roundtrip", Test_Json_Roundtrip)
Test("P0-02 Json string escaping", Test_Json_StringEscaping)
Test("P0-02 Json nested arrays", Test_Json_NestedArrays)
Test("P0-02 Json boolean and null", Test_Json_BooleanAndNull)
Test("P0-02 Json unicode", Test_Json_Unicode)

Test("P0-02 Config defaults", Test_Config_Defaults)
Test("P0-02 Config invalid json no crash", Test_Config_InvalidJson_NoCrash)
Test("P0-02 Config merge precedence", Test_Config_Merge_Precedence)
Test("P0-02 Config deep merge nested", Test_Config_DeepMerge_Nested)
Test("P0-02 Config array replacement", Test_Config_ArrayReplacement)

Test("P0-02 Log write", Test_Log_Write)
Test("P0-02 Log rotation", Test_Log_Rotation)
