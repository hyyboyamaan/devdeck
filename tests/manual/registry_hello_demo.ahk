#Requires AutoHotkey v2.0
#SingleInstance Force

DllCall("SetThreadDpiAwarenessContext", "ptr", -4)

#Include "..\..\lib\JSON.ahk"
#Include "..\..\core\Json.ahk"
#Include "..\..\core\Log.ahk"
#Include "..\..\core\Config.ahk"
#Include "..\..\core\Fuzzy.ahk"
#Include "..\..\core\Overlay.ahk"
#Include "..\..\core\Registry.ahk"

class HelloModule extends Module {
    __New() {
        this.name := "hello"
        this.title := "Hello Demo"
        this.defaultHotkey := "^!h"
    }

    Init(cfg) {
        Log.Info("HelloModule initialized")
    }

    Invoke(ctx) {
        items := [
            Item({
                id: "greet",
                title: "Say Hello",
                subtitle: "Show a greeting message",
                tag: "demo",
                actions: [{key: "Enter", label: "Greet", run: (it, c) => MsgBox("Hello from DevDeck!")}]
            }),
            Item({
                id: "time",
                title: "Show Current Time",
                subtitle: "Displays A_Now",
                tag: "demo",
                actions: [{key: "Enter", label: "Show", run: (it, c) => MsgBox("Time: " FormatTime(A_Now, "yyyy-MM-dd HH:mm:ss"))}]
            })
        ]
        Overlay.Show((q, c) => items, ctx, {placeholder: "Hello module actions..."})
    }
}

Registry.Register(HelloModule())
Registry.StartAll()
FileAppend("HelloModule registered on Ctrl+Alt+H and tray menu.`n", "*")
Persistent()
