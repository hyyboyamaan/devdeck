#Requires AutoHotkey v2.0

; Minimal test harness helper functions for DevDeck
Assert(condition, message := "Assertion failed") {
    if (!condition) {
        FileAppend("FAIL: " message "`n", "*")
        ExitApp(1)
    }
}

AssertEqual(expected, actual, message := "") {
    if (expected != actual) {
        msg := message != "" ? message : "Expected '" expected "', got '" actual "'"
        FileAppend("FAIL: " msg "`n", "*")
        ExitApp(1)
    }
}

Pass(suiteName) {
    FileAppend("PASS: " suiteName "`n", "*")
}
