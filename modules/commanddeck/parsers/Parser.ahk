#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK COMMANDDECK PARSER FRAMEWORK
; ============================================================

class Command {
    source := ""
    name := ""
    command := ""
    cwd := ""
    description := ""

    __New(props := "") {
        if !IsObject(props)
            return
        for k in ["source", "name", "command", "cwd", "description"] {
            if (props is Map && props.Has(k))
                this.%k% := props[k]
            else if (!(props is Map) && props.HasOwnProp(k))
                this.%k% := props.%k%
        }
    }
}

class Parser {
    Detect(root) {
        return false
    }

    Parse(root) {
        return []
    }
}

class ParserRegistry {
    static _parsers := []

    static Register(p) {
        this._parsers.Push(p)
    }

    static Clear() {
        this._parsers := []
    }

    static ParseAll(root) {
        cmds := []
        if (root = "" || !DirExist(root))
            return cmds
        for p in this._parsers {
            try {
                if p.Detect(root) {
                    for c in p.Parse(root)
                        cmds.Push(c)
                }
            } catch as e {
                Log.Warn("CommandDeck parser failed", e.Message)
            }
        }
        return cmds
    }
}
