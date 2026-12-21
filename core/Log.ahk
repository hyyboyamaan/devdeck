#Requires AutoHotkey v2.0

; Log to %LOCALAPPDATA%\DevDeck\devdeck.log, rotated at ~1 MB, 3 files kept.
class Log {
    static MaxBytes := 1048576
    static Keep := 3
    static LogFile := EnvGet("LOCALAPPDATA") "\DevDeck\devdeck.log"

    static Write(level, msg, extra?) {
        try {
            SplitPath(this.LogFile, , &dir)
            if !DirExist(dir)
                DirCreate(dir)
            timestamp := FormatTime(A_Now, "yyyy-MM-dd HH:mm:ss")
            entry := timestamp " [" level "] " String(msg)
            if IsSet(extra) && extra != ""
                entry .= " " String(extra)
            this.Rotate()
            FileAppend(entry "`r`n", this.LogFile, "UTF-8")
        } catch as e {
            ; Never let logging break the app; fall back to stderr.
            try FileAppend("Log error: " e.Message "`n", "*")
        }
    }

    static Debug(msg, extra?) {
        this.Write("DBG", msg, extra?)
    }

    static Info(msg, extra?) {
        this.Write("INF", msg, extra?)
    }

    static Warn(msg, extra?) {
        this.Write("WRN", msg, extra?)
    }

    static Error(msg, extra?) {
        this.Write("ERR", msg, extra?)
    }

    static Rotate() {
        if !FileExist(this.LogFile)
            return
        if (this.MaxBytes <= 0 || this.Keep < 1)
            return
        try {
            size := FileGetSize(this.LogFile)
        } catch {
            return
        }
        if (size < this.MaxBytes)
            return
        ; Shift .1 -> .2 -> .3 (drop the oldest), then current log -> .1.
        try {
            i := this.Keep - 1
            while (i >= 1) {
                if FileExist(this.LogFile "." i)
                    FileMove(this.LogFile "." i, this.LogFile "." (i + 1), 1)
                i--
            }
            FileMove(this.LogFile, this.LogFile ".1", 1)
        } catch as e {
            try FileAppend("Log rotation error: " e.Message "`n", "*")
        }
    }
}
