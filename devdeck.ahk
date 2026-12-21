#Requires AutoHotkey v2.0
#SingleInstance Force

; Enforce 64-bit
if (A_PtrSize != 8) {
    MsgBox("DevDeck requires AutoHotkey 64-bit.", "Error", "IconX")
    ExitApp
}

; Tray menu
A_TrayMenu.Delete()
A_TrayMenu.Add("Exit", (*) => ExitApp())

; Basic startup logic
DllCall("SetThreadDpiAwarenessContext", "ptr", -4)

; Keep running for tray icon
Persistent
