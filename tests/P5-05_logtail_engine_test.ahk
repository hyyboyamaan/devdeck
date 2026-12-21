#Requires AutoHotkey v2.0

; ============================================================
; P5-05 LOGTAIL ENGINE TESTS
; ============================================================

Test_P5_05_TailerLifecycle() {
    baseDir := A_Temp "\devdeck_p5_05_" A_TickCount
    DirCreate(baseDir)
    logFile := baseDir "\app.log"
    rotFile := baseDir "\app.log.1"

    ; 1. Initial write with CRLF & LF + partial line
    f := FileOpen(logFile, "w", "UTF-8-RAW")
    f.Write("line1`r`nline2`npartial")
    f.Close()

    tailer := LogTailer(logFile, {maxLines: 5, idleFlushMs: 50})
    l1 := tailer.Poll()
    Assert.Equal(2, l1.Length, "Should emit only 2 complete lines, buffering 'partial'")
    Assert.Equal("line1", l1[1].text)
    Assert.Equal("line2", l1[2].text)

    ; 2. Idle flush of partial line, then complete it without duplication
    Sleep(70)
    tailer.Poll()
    Assert.Equal(3, tailer.Lines().Length, "Idle poll should flush partial line")
    Assert.True(tailer.Lines()[3].partial)
    Assert.Equal("partial", tailer.Lines()[3].text)

    f := FileOpen(logFile, "a", "UTF-8-RAW")
    f.Write("_done`n")
    f.Close()
    tailer.Poll()
    Assert.Equal(3, tailer.Lines().Length, "Completing flushed partial line must replace, not duplicate")
    Assert.Equal("partial_done", tailer.Lines()[3].text)
    Assert.True(!tailer.Lines()[3].partial)

    ; 3. Rotation (rename + new file)
    FileMove(logFile, rotFile, true)
    FileAppend("rotated_1`nrotated_2`n", logFile, "UTF-8-RAW")
    lRot := tailer.Poll()
    Assert.Equal(2, lRot.Length, "Rotation should detect new file identity and emit new lines")
    Assert.Equal("rotated_1", lRot[1].text)

    ; 4. Truncation
    f := FileOpen(logFile, "w", "UTF-8-RAW")
    f.Write("trunc_1`n")
    f.Close()
    lTrunc := tailer.Poll()
    Assert.Equal(1, lTrunc.Length, "Truncation should reset offset and read new content")
    Assert.Equal("trunc_1", lTrunc[1].text)

    ; 5. Ring buffer cap (maxLines = 5)
    f := FileOpen(logFile, "a", "UTF-8-RAW")
    f.Write("a`nb`nc`nd`n")
    f.Close()
    tailer.Poll()
    Assert.Equal(5, tailer.Lines().Length, "Ring buffer should cap at maxLines=5")
    Assert.Equal("d", tailer.Lines()[5].text)

    ; 6. UTF-16 LE BOM file
    u16File := baseDir "\u16.log"
    FileAppend("hello utf16`r`nsecond`r`n", u16File, "UTF-16")
    t16 := LogTailer(u16File)
    l16 := t16.Poll()
    Assert.Equal(2, l16.Length)
    Assert.Equal("hello utf16", l16[1].text)

    try DirDelete(baseDir, true)
}

Test("P5-05: LogTailer shared read, partial flush, rotation, truncation, ring cap & UTF-16", Test_P5_05_TailerLifecycle)
