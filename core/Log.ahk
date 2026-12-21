#Requires AutoHotkey v2.0

; Log to %LOCALAPPDATA%\DevDeck\devdeck.log, rotated at ~1 MB, 3 files kept.
class Log {
    static MaxBytes := 1048576
    static Keep := 3
    static LogFile := EnvGet("LOCALAPPDATA") "\DevDeck\devdeck.log"

    static Write(level, msg, extra?) {
        try {
            this.Rotate()
            Dir := this.LogFile
            SplitPath(Dir, , &dir)
            if !DirExist(dir)
                DirCreate(dir)
            entry := Format("{1:yyyy-MM-dd HH:mm:ss} [{2}] {3}", A_Now, level, msg)
            if IsSet(extra) && extra != ""
                entry .= " " String(extra)
            FileAppend(entry "`r`n", this.LogFile, "UTF-8")
        } catch as e {
            ; Never let logging break the app; fall back to stderr.
            try FileAppend("Log error: " e.Message "`n", "*")
        }
    }

    static Debug(msg, extra?) {
        if !IsSet(extra)
            return this.Write("DBG", msg)
        this.Write("DBG", msg, extra)
    }

    static Info(msg, extra?) {
        if !IsSet(extra)
            return this.Write("INF", msg)
        this.Write("INF", msg, extra)
    }

    static Warn(msg, extra?) {
        if !IsSet(extra)
            return this.Write("WRN", msg)
        this.Write("WRN", msg, extra)
    }

    static Error(msg, extra?) {
        if !IsSet(extra)
            return this.Write("ERR", msg)
        this.Write("ERR", msg, extra)
    }

    static Rotate() {
        if !FileExist(this.LogFile)
            return
        size := 0
        try
            size := FileGetSize(this.LogFile)
        catch {
            return
        }
        if size < this.MaxBytes
            return
        ; Shift .1 -> .2 -> .3 (drop the oldest), then current log -> .1.
        i := 1
        while i < this.Keep {
            if FileExist(this.LogFile "." i)
                FileMove(this.LogFile "." i, this.LogFile "." (i + 1), 1)
            i++
        }
        FileMove(this.LogFile, this.LogFile ".1", 1)
    }
}
