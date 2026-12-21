#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK COMMANDDECK MODULE
; ============================================================
; Aggregates project commands from all parsers + .devdeck.json,
; ranks by pin + frecency, and runs via CommandRunner.
; ============================================================

#Include "parsers\Parser.ahk"
#Include "parsers\PackageJson.ahk"
#Include "parsers\Makefile.ahk"
#Include "parsers\Justfile.ahk"
#Include "parsers\DockerCompose.ahk"
#Include "parsers\Procfile.ahk"
#Include "parsers\Pyproject.ahk"
#Include "parsers\VsCodeTasks.ahk"
#Include "Runner.ahk"

class CommandDeckModule extends Module {
    static HistoryPath := EnvGet("LOCALAPPDATA") "\DevDeck\commanddeck_history.json"
    _defaultMode := "spawn"

    __New() {
        this.name := "commanddeck"
        this.title := "CommandDeck"
        this.defaultHotkey := "^!c"
        CommandDeckModule._EnsureParsers()
    }

    static _EnsureParsers() {
        if (ParserRegistry._parsers.Length = 0) {
            ParserRegistry.Register(PackageJsonParser())
            ParserRegistry.Register(MakefileParser())
            ParserRegistry.Register(JustfileParser())
            ParserRegistry.Register(DockerComposeParser())
            ParserRegistry.Register(ProcfileParser())
            ParserRegistry.Register(PyprojectParser())
            ParserRegistry.Register(VsCodeTasksParser())
        }
    }

    Init(cfg) {
        if (cfg is Map && cfg.Has("mode"))
            this._defaultMode := String(cfg["mode"])
    }

    Invoke(ctx) {
        if !IsObject(ctx)
            ctx := ContextDetect.Capture()

        root := ctx.projectRoot != "" ? ctx.projectRoot : ctx.cwd
        if (root = "" || !DirExist(root)) {
            this._ShowProjectPicker(ctx)
            return
        }

        this._ShowForRoot(root, ctx)
    }

    _ShowForRoot(root, ctx) {
        cmds := CommandDeckModule.CollectCommands(root)
        hist := CommandDeckModule.LoadHistory()
        ranked := CommandDeckModule.RankCommands(cmds, hist, root)
        items := this._BuildItems(ranked, hist, root, ctx)

        Overlay.Show(
            (q, c) => items,
            ctx,
            {placeholder: "CommandDeck (" root ")...", preview: true}
        )
    }

    _ShowProjectPicker(ctx) {
        hist := CommandDeckModule.LoadHistory()
        items := [
            Item({
                id: "__pick_dir__",
                title: "Choose Project Folder...",
                subtitle: "No project detected from active window",
                tag: "browse",
                actions: [{key: "Enter", label: "Browse", run: (it, c) => this._BrowseProject(c)}]
            })
        ]

        if (hist.Has("recent_projects") && hist["recent_projects"] is Array) {
            for proj in hist["recent_projects"] {
                if DirExist(proj) {
                    p := proj
                    items.Push(Item({
                        id: "proj:" p,
                        title: p,
                        subtitle: "Recent project",
                        tag: "recent",
                        actions: [{key: "Enter", label: "Open", run: ((r) => (it, c) => this._ShowForRoot(r, c))(p)}]
                    }))
                }
            }
        }

        Overlay.Show((q, c) => items, ctx, {placeholder: "Select a project folder..."})
    }

    _BrowseProject(ctx) {
        picked := DirSelect("", 3, "Select Project Folder")
        if (picked != "")
            this._ShowForRoot(picked, ctx)
    }

    static CollectCommands(root) {
        CommandDeckModule._EnsureParsers()
        cmds := ParserRegistry.ParseAll(root)

        ; Custom commands from <root>\.devdeck.json
        try {
            projCfg := Config.ReadFile(root "\.devdeck.json")
            if (projCfg.Has("commands") && projCfg["commands"] is Array) {
                for c in projCfg["commands"] {
                    if !(c is Map) || !c.Has("command")
                        continue
                    cmds.Push(Command({
                        source: ".devdeck.json",
                        name: c.Has("name") ? String(c["name"]) : String(c["command"]),
                        command: String(c["command"]),
                        cwd: c.Has("cwd") ? String(c["cwd"]) : root,
                        description: c.Has("description") ? String(c["description"]) : "Custom project command"
                    }))
                }
            }
        } catch as e {
            Log.Warn("CommandDeck custom commands read failed", e.Message)
        }
        return cmds
    }

    static RankCommands(cmds, hist, root := "") {
        if !(cmds is Array)
            return []
        entries := (hist is Map && hist.Has("entries") && hist["entries"] is Map) ? hist["entries"] : Map()
        nowSec := DateDiff(A_NowUTC, "19700101000000", "Seconds")

        scored := []
        for idx, cmd in cmds {
            key := root "|" cmd.source "|" cmd.name
            pinned := false
            frecency := 0.0
            if (entries.Has(key) && entries[key] is Map) {
                e := entries[key]
                pinned := e.Has("pinned") ? !!e["pinned"] : false
                cnt := e.Has("count") ? Number(e["count"]) : 0
                lastTs := e.Has("lastTs") ? Number(e["lastTs"]) : nowSec
                ageHours := Max(0.0, (nowSec - lastTs) / 3600.0)
                frecency := cnt * (1.0 / (1.0 + ageHours / 24.0))
            }
            scored.Push({cmd: cmd, pinned: pinned, frecency: frecency, idx: idx})
        }

        ; Insertion sort (stable, small list)
        i := 2
        while (i <= scored.Length) {
            cur := scored[i]
            j := i - 1
            while (j >= 1 && CommandDeckModule._CompareScored(cur, scored[j]) < 0) {
                scored[j + 1] := scored[j]
                j -= 1
            }
            scored[j + 1] := cur
            i += 1
        }

        out := []
        for s in scored
            out.Push(s.cmd)
        return out
    }

    static _CompareScored(a, b) {
        if (a.pinned != b.pinned)
            return a.pinned ? -1 : 1
        if (a.frecency != b.frecency)
            return (a.frecency > b.frecency) ? -1 : 1
        return a.idx - b.idx
    }

    static RecordUse(hist, root, cmd) {
        if !(hist is Map)
            hist := Map()
        if !hist.Has("entries") || !(hist["entries"] is Map)
            hist["entries"] := Map()
        if !hist.Has("recent_projects") || !(hist["recent_projects"] is Array)
            hist["recent_projects"] := []

        key := root "|" cmd.source "|" cmd.name
        entries := hist["entries"]
        entry := entries.Has(key) && entries[key] is Map ? entries[key] : Map("count", 0, "pinned", false)
        entry["count"] := (entry.Has("count") ? entry["count"] : 0) + 1
        entry["lastTs"] := DateDiff(A_NowUTC, "19700101000000", "Seconds")
        entries[key] := entry

        ; Update recent_projects
        newRecent := [root]
        for p in hist["recent_projects"] {
            if (p != root && newRecent.Length < 10)
                newRecent.Push(p)
        }
        hist["recent_projects"] := newRecent
        return hist
    }

    static TogglePin(hist, root, cmd) {
        if !(hist is Map)
            hist := Map()
        if !hist.Has("entries") || !(hist["entries"] is Map)
            hist["entries"] := Map()
        key := root "|" cmd.source "|" cmd.name
        entries := hist["entries"]
        entry := entries.Has(key) && entries[key] is Map ? entries[key] : Map("count", 0, "pinned", false)
        entry["pinned"] := !(entry.Has("pinned") ? !!entry["pinned"] : false)
        entries[key] := entry
        return entry["pinned"]
    }

    static LoadHistory() {
        if !FileExist(this.HistoryPath)
            return Map("entries", Map(), "recent_projects", [])
        try {
            data := Json.Parse(FileRead(this.HistoryPath, "UTF-8"))
            if (data is Map)
                return data
        } catch as e {
            Log.Warn("CommandDeck LoadHistory failed", e.Message)
        }
        return Map("entries", Map(), "recent_projects", [])
    }

    static SaveHistory(hist) {
        try {
            SplitPath(this.HistoryPath, , &dir)
            if !DirExist(dir)
                DirCreate(dir)
            raw := Json.Stringify(hist, 2)
            FileOpen(this.HistoryPath, "w", "UTF-8").Write(raw)
        } catch as e {
            Log.Warn("CommandDeck SaveHistory failed", e.Message)
        }
    }

    _BuildItems(cmds, hist, root, ctx) {
        items := []
        entries := (hist is Map && hist.Has("entries") && hist["entries"] is Map) ? hist["entries"] : Map()

        for idx, cmd in cmds {
            key := root "|" cmd.source "|" cmd.name
            pinned := (entries.Has(key) && entries[key] is Map && entries[key].Has("pinned") && entries[key]["pinned"])
            prefix := pinned ? "* " : ""

            items.Push(Item({
                id: key ":" idx,
                title: prefix cmd.name,
                subtitle: cmd.command "  (" cmd.source ")",
                detail: "Command : " cmd.command "`r`nSource  : " cmd.source "`r`nCWD     : " cmd.cwd "`r`nInfo    : " cmd.description,
                tag: cmd.source,
                data: cmd,
                actions: [
                    {key: "Enter", label: "Run (" this._defaultMode ")", run: ((cm, r, m) => (it, c) => this._ExecAndRecord(cm, r, c, m))(cmd, root, this._defaultMode)},
                    {key: "Ctrl+T", label: "New Tab", run: ((cm, r) => (it, c) => this._ExecAndRecord(cm, r, c, "spawn"))(cmd, root)},
                    {key: "Ctrl+B", label: "Background", run: ((cm, r) => (it, c) => this._ExecAndRecord(cm, r, c, "background"))(cmd, root)},
                    {key: "Ctrl+E", label: "Edit & Run", run: ((cm, r, m) => (it, c) => this._EditAndRun(cm, r, c, m))(cmd, root, this._defaultMode)},
                    {key: "Ctrl+C", label: "Copy", run: ((cm) => (it, c) => (A_Clipboard := cm.command))(cmd)},
                    {key: "Ctrl+P", label: "Pin/Unpin", run: ((cm, r) => (it, c) => this._PinCommand(cm, r))(cmd, root)}
                ]
            }))
        }
        return items
    }

    _ExecAndRecord(cmd, root, ctx, mode) {
        hist := CommandDeckModule.LoadHistory()
        CommandDeckModule.RecordUse(hist, root, cmd)
        CommandDeckModule.SaveHistory(hist)
        CommandRunner.Run(cmd, ctx, mode)
    }

    _EditAndRun(cmd, root, ctx, mode) {
        ib := InputBox("Edit command before running:", "CommandDeck", "w520 h130", cmd.command)
        if (ib.Result = "OK" && ib.Value != "") {
            edited := Command({source: cmd.source, name: cmd.name, command: ib.Value, cwd: cmd.cwd, description: cmd.description})
            this._ExecAndRecord(edited, root, ctx, mode)
        }
    }

    _PinCommand(cmd, root) {
        hist := CommandDeckModule.LoadHistory()
        CommandDeckModule.TogglePin(hist, root, cmd)
        CommandDeckModule.SaveHistory(hist)
    }
}
