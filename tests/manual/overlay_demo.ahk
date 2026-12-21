#Requires AutoHotkey v2.0
#SingleInstance Force

DllCall("SetThreadDpiAwarenessContext", "ptr", -4)

#Include "..\..\lib\JSON.ahk"
#Include "..\..\core\Json.ahk"
#Include "..\..\core\Log.ahk"
#Include "..\..\core\Config.ahk"
#Include "..\..\core\Fuzzy.ahk"
#Include "..\..\core\Overlay.ahk"

; Generate 5,000 synthetic items
items := []
loop 5000 {
    items.Push(Item({
        id: String(A_Index),
        title: "task_" A_Index " (npm run build_" Mod(A_Index, 50) ")",
        subtitle: "src/module_" Mod(A_Index, 20) "/index.ts",
        detail: "Synthetic detail for item #" A_Index "`nLine 2: ready to execute.",
        tag: Mod(A_Index, 2) = 0 ? "npm" : "git",
        actions: [
            {key: "Enter", label: "Run", run: (it, ctx) => MsgBox("Ran: " it.title)},
            {key: "Ctrl+C", label: "Copy ID", run: (it, ctx) => (A_Clipboard := it.id)}
        ]
    }))
}

; Measure filter timings for sample queries and print to stdout
for q in ["", "npm", "b42", "xyz_none"] {
    t0 := A_TickCount
    res := Overlay.FilterItems(q, items, 200)
    ms := A_TickCount - t0
    FileAppend("Filter '" q "' -> " res.total " matches (" res.visible.Length " shown) in " ms " ms`n", "*")
}

Overlay.Show(
    (query, ctx) => items,
    "",
    {
        placeholder: "Search 5,000 synthetic items...",
        preview: true,
        onClose: (*) => ExitApp(0)
    }
)
