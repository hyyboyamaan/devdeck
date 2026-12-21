#Requires AutoHotkey v2.0

; ============================================================
; P3-01 Transform Registry & Plugin Format Tests
; ============================================================

#Include "..\modules\clipforge\Registry.ahk"

Test_P301_RegisterAndSafeExecution() {
    TransformRegistry.Clear()

    TransformRegistry.Register({
        id: "upper",
        title: "UPPERCASE",
        group: "Text",
        description: "Convert to uppercase",
        accepts: (t) => 0.5,
        run: (t, opts := "") => {text: StrUpper(t), error: ""}
    })

    TransformRegistry.Register({
        id: "bomb",
        title: "Throwing Transform",
        group: "Test",
        description: "Always throws",
        accepts: (t) => _ThrowHelper(),
        run: (t, opts := "") => _ThrowHelper()
    })

    Assert.Equal(2, TransformRegistry.All().Length, "Registers 2 transforms")

    up := TransformRegistry.Get("upper")
    Assert.Equal(0.5, TransformRegistry.SafeAccepts(up, "hi"), "SafeAccepts returns score")
    res := TransformRegistry.SafeRun(up, "hi")
    Assert.Equal("HI", res.text, "SafeRun returns transformed text")
    Assert.Equal("", res.error, "SafeRun returns empty error")

    bomb := TransformRegistry.Get("bomb")
    Assert.Equal(0.0, TransformRegistry.SafeAccepts(bomb, "hi"), "Throwing accepts() degrades to 0.0")
    badRes := TransformRegistry.SafeRun(bomb, "hi")
    Assert.True(badRes.error != "", "Throwing run() returns error without crashing")

    TransformRegistry.Clear()
}

Test_P301_UserLoaderGeneration() {
    base := A_Temp "\DevDeckUserTransforms_" ProcessExist()
    loader := A_Temp "\DevDeckLoader_" ProcessExist() ".ahk"
    DirCreate(base)
    FileAppend("; custom", base "\my_custom.ahk", "UTF-8")

    try {
        files := TransformRegistry.SyncUserTransformsLoader(base, loader)
        Assert.Equal(1, files.Length, "Discovers user .ahk transform")
        content := FileRead(loader, "UTF-8")
        Assert.True(InStr(content, "my_custom.ahk") > 0, "Generates #Include in loader")
    } finally {
        try DirDelete(base, true)
        try FileDelete(loader)
    }
}

_ThrowHelper() {
    throw Error("boom")
}

Test("P3-01 TransformRegistry safe execution", Test_P301_RegisterAndSafeExecution)
Test("P3-01 TransformRegistry user loader", Test_P301_UserLoaderGeneration)
