#Requires AutoHotkey v2.0
#SingleInstance Force
; Non-interactive: uncaught errors print to stderr, never a modal box.
#ErrorStdOut

; Single entry point includes everything, in dependency order.
#Include "..\lib\JSON.ahk"
#Include "..\core\Json.ahk"
#Include "..\core\Log.ahk"
#Include "..\core\Config.ahk"
#Include "harness.ahk"

#Include "P0-02_test.ahk"

ExitApp(0)
