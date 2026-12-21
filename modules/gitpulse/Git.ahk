#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK GITPULSE - GIT SERVICE LAYER
; ============================================================
; Runs git exclusively via Exec with GIT_TERMINAL_PROMPT=0 and
; GIT_OPTIONAL_LOCKS=0, short-TTL caching, and porcelain=v2 parsing.
; ============================================================

class GitService {
    static _cache := Map()
    static _TTL_MS := 2000

    static ClearCache() {
        this._cache := Map()
    }

    static IsGitAvailable() {
        res := Exec.Capture("git --version", {timeoutMs: 3000})
        return res.exitCode = 0
    }

    static _RunGit(repoRoot, args, timeoutMs := 5000) {
        env := Map("GIT_TERMINAL_PROMPT", "0", "GIT_OPTIONAL_LOCKS", "0")
        cmd := 'git -C "' repoRoot '" ' args
        return Exec.Capture(cmd, {timeoutMs: timeoutMs, env: env})
    }

    static RepoRoot(dir) {
        if (dir = "" || !DirExist(dir))
            return ""
        res := this._RunGit(dir, "rev-parse --show-toplevel")
        if (res.exitCode != 0)
            return ""
        return StrReplace(Trim(res.stdout, " `t`r`n"), "/", "\")
    }

    static Status(root, useCache := true) {
        if (useCache && this._cache.Has("status:" root)) {
            entry := this._cache["status:" root]
            if (A_TickCount - entry.ts < this._TTL_MS)
                return entry.val
        }

        res := this._RunGit(root, "status --porcelain=v2 --branch")
        if (res.exitCode != 0)
            return {ok: false, branch: "", upstream: "", ahead: 0, behind: 0, staged: 0, unstaged: 0, untracked: 0, detached: false, unborn: false, entries: []}

        parsed := this.ParsePorcelainV2(res.stdout)
        this._cache["status:" root] := {ts: A_TickCount, val: parsed}
        return parsed
    }

    static ParsePorcelainV2(output) {
        st := {
            ok: true,
            branch: "",
            upstream: "",
            ahead: 0,
            behind: 0,
            staged: 0,
            unstaged: 0,
            untracked: 0,
            detached: false,
            unborn: false,
            entries: []
        }

        for _, raw in StrSplit(StrReplace(output, "`r`n", "`n"), "`n") {
            ln := RTrim(raw, "`r")
            if (ln = "")
                continue
            if (SubStr(ln, 1, 14) = "# branch.head ") {
                b := SubStr(ln, 15)
                if (b = "(detached)") {
                    st.detached := true
                    st.branch := "(detached)"
                } else {
                    st.branch := b
                }
            } else if (SubStr(ln, 1, 18) = "# branch.upstream ") {
                st.upstream := SubStr(ln, 19)
            } else if (SubStr(ln, 1, 12) = "# branch.ab ") {
                if RegExMatch(ln, "\+(\d+)\s+-(\d+)", &ab) {
                    st.ahead := Integer(ab[1])
                    st.behind := Integer(ab[2])
                }
            } else if (SubStr(ln, 1, 2) = "1 " || SubStr(ln, 1, 2) = "2 " || SubStr(ln, 1, 2) = "u ") {
                parts := StrSplit(ln, " ")
                xy := parts.Length >= 2 ? parts[2] : ".."
                x := SubStr(xy, 1, 1)
                y := SubStr(xy, 2, 1)
                if (x != "." && x != " ")
                    st.staged += 1
                if (y != "." && y != " ")
                    st.unstaged += 1
                path := parts[parts.Length]
                st.entries.Push({xy: xy, path: path})
            } else if (SubStr(ln, 1, 2) = "? ") {
                st.untracked += 1
                st.entries.Push({xy: "??", path: SubStr(ln, 3)})
            }
        }
        return st
    }

    static Branches(root) {
        res := this._RunGit(root, 'for-each-ref --sort=-committerdate --format="%(refname:short)|%(HEAD)" refs/heads refs/remotes')
        if (res.exitCode != 0)
            return []
        out := []
        for _, ln in StrSplit(StrReplace(res.stdout, "`r`n", "`n"), "`n") {
            t := Trim(ln)
            if (t = "")
                continue
            p := StrSplit(t, "|")
            out.Push({name: p[1], current: (p.Length >= 2 && p[2] = "*")})
        }
        return out
    }

    static Stashes(root) {
        res := this._RunGit(root, "stash list")
        if (res.exitCode != 0)
            return []
        out := []
        for _, ln in StrSplit(StrReplace(res.stdout, "`r`n", "`n"), "`n") {
            t := Trim(ln)
            if (t != "")
                out.Push(t)
        }
        return out
    }

    static LogSummary(root, count := 15) {
        res := this._RunGit(root, 'log -n ' Integer(count) ' --format="%h|%an|%ar|%s"')
        if (res.exitCode != 0)
            return []
        out := []
        for _, ln in StrSplit(StrReplace(res.stdout, "`r`n", "`n"), "`n") {
            t := Trim(ln)
            if (t = "")
                continue
            p := StrSplit(t, "|", , 4)
            out.Push({
                hash: p.Length >= 1 ? p[1] : "",
                author: p.Length >= 2 ? p[2] : "",
                when: p.Length >= 3 ? p[3] : "",
                subject: p.Length >= 4 ? p[4] : ""
            })
        }
        return out
    }

    static Diff(root, staged := false) {
        args := staged ? "diff --cached" : "diff"
        res := this._RunGit(root, args, 8000)
        return res.exitCode = 0 ? res.stdout : ""
    }

    static RemoteUrl(root, remote := "origin") {
        res := this._RunGit(root, "remote get-url " remote)
        return res.exitCode = 0 ? Trim(res.stdout, " `t`r`n") : ""
    }

    static BuildPrUrl(remoteUrl, branch, targetBranch := "main") {
        if (remoteUrl = "" || branch = "")
            return ""
        u := Trim(remoteUrl)
        ; Normalize SSH git@host:org/repo.git -> https://host/org/repo
        if RegExMatch(u, "^git@([^:]+):(.+?)(?:\.git)?$", &m)
            u := "https://" m[1] "/" m[2]
        else
            u := RegExReplace(u, "\.git$", "")

        if InStr(u, "github.com")
            return u "/compare/" targetBranch "..." branch "?expand=1"
        if InStr(u, "gitlab")
            return u "/-/merge_requests/new?merge_request[source_branch]=" branch
        if InStr(u, "bitbucket.org")
            return u "/pull-requests/new?source=" branch
        if InStr(u, "dev.azure.com") || InStr(u, "visualstudio.com")
            return u "/pullrequestcreate?sourceRef=" branch "&targetRef=" targetBranch
        return u
    }
}
