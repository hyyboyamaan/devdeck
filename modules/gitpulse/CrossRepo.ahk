#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK GITPULSE - CROSS-REPO STATUS (P4-04)
; ============================================================
; Discovers git repositories from configured roots and scan
; directories, computes needs-attention sorting, and runs
; concurrency-limited, cancellable status scans and fetches.
; ============================================================

class CrossRepoService {
    static _activeScans := Map()
    static _nextScanId := 1

    static DiscoverRepos(cfg) {
        seen := Map()
        repos := []

        if !(cfg is Map)
            return repos

        if (cfg.Has("repos") && cfg["repos"] is Array) {
            for r in cfg["repos"] {
                norm := this._NormalizePath(r)
                if (norm != "" && this._IsGitRepo(norm)) {
                    key := StrLower(norm)
                    if !seen.Has(key) {
                        seen[key] := true
                        repos.Push(norm)
                    }
                }
            }
        }

        if (cfg.Has("scan_dirs") && cfg["scan_dirs"] is Array) {
            for dir in cfg["scan_dirs"] {
                normDir := this._NormalizePath(dir)
                if (normDir = "" || !DirExist(normDir))
                    continue
                if (this._IsGitRepo(normDir)) {
                    key := StrLower(normDir)
                    if !seen.Has(key) {
                        seen[key] := true
                        repos.Push(normDir)
                    }
                }
                loop files normDir "\*", "D" {
                    sub := A_LoopFileFullPath
                    if (this._IsGitRepo(sub)) {
                        key := StrLower(sub)
                        if !seen.Has(key) {
                            seen[key] := true
                            repos.Push(sub)
                        }
                    }
                }
            }
        }
        return repos
    }

    static _NormalizePath(p) {
        p := Trim(String(p), " `t`r`n`"'")
        p := StrReplace(p, "/", "\")
        return RTrim(p, "\")
    }

    static _IsGitRepo(dir) {
        if (dir = "" || !DirExist(dir))
            return false
        gitPath := dir "\.git"
        return DirExist(gitPath) != "" || FileExist(gitPath) != ""
    }

    static NeedsAttentionScore(st) {
        if !IsObject(st) || !st.ok
            return 1
        dirty := st.staged + st.unstaged + st.untracked
        score := 0
        if (dirty > 0)
            score += 10000 + dirty * 10
        if (st.behind > 0)
            score += 1000 + st.behind * 10
        if (st.ahead > 0)
            score += 100 + st.ahead
        return score
    }

    static SortByAttention(entries) {
        n := entries.Length
        if (n <= 1)
            return entries
        ; Simple insertion sort (stable, fast for <= hundreds of repos)
        i := 2
        while (i <= n) {
            cur := entries[i]
            j := i - 1
            while (j >= 1 && (entries[j].score < cur.score || (entries[j].score = cur.score && StrCompare(entries[j].name, cur.name) > 0))) {
                entries[j + 1] := entries[j]
                j--
            }
            entries[j + 1] := cur
            i++
        }
        return entries
    }

    static InspectRepo(root) {
        st := GitService.Status(root, false)
        SplitPath(root, &name)
        return {
            root: root,
            name: name != "" ? name : root,
            status: st,
            score: this.NeedsAttentionScore(st),
            dirty: st.staged + st.unstaged + st.untracked
        }
    }

    static ScanAll(repos) {
        results := []
        for r in repos {
            results.Push(this.InspectRepo(r))
        }
        return this.SortByAttention(results)
    }

    static StartScan(repos, maxConcurrency := 4, onProgress := "", onDone := "") {
        scanId := this._nextScanId++
        maxC := Max(1, Integer(maxConcurrency))
        state := {
            id: scanId,
            repos: repos,
            index: 1,
            maxConcurrency: maxC,
            cancelled: false,
            done: false,
            results: [],
            onProgress: onProgress,
            onDone: onDone
        }
        this._activeScans[scanId] := state
        SetTimer(() => this._StepScan(scanId), -1)
        return scanId
    }

    static CancelScan(scanId) {
        if this._activeScans.Has(scanId) {
            this._activeScans[scanId].cancelled := true
            return true
        }
        return false
    }

    static IsScanDone(scanId) {
        if !this._activeScans.Has(scanId)
            return true
        return this._activeScans[scanId].done
    }

    static _StepScan(scanId) {
        if !this._activeScans.Has(scanId)
            return
        st := this._activeScans[scanId]
        if (st.cancelled) {
            st.done := true
            if (st.onDone != "")
                st.onDone.Call(this.SortByAttention(st.results), true)
            return
        }

        processed := 0
        while (st.index <= st.repos.Length && processed < st.maxConcurrency) {
            if (st.cancelled)
                break
            r := st.repos[st.index]
            st.index++
            st.results.Push(this.InspectRepo(r))
            processed++
        }

        if (st.onProgress != "")
            st.onProgress.Call(st.results.Length, st.repos.Length)

        if (st.cancelled || st.index > st.repos.Length) {
            st.done := true
            if (st.onDone != "")
                st.onDone.Call(this.SortByAttention(st.results), st.cancelled)
            return
        }
        SetTimer(() => this._StepScan(scanId), -1)
    }

    static FetchRepo(root) {
        res := GitService._RunGit(root, "fetch --all --prune", 15000)
        GitService.ClearCache()
        return res
    }

    static FetchAll(repos, maxConcurrency := 4) {
        results := []
        for r in repos {
            results.Push({root: r, res: this.FetchRepo(r)})
        }
        return results
    }

    static OpenInTerminal(root) {
        cmd := CommandRunner.BuildSpawnCommand("", root, "pwsh", true)
        return Exec.Spawn(cmd, {cwd: root})
    }

    static OpenInEditor(root, editorCmd := "code") {
        return Exec.Spawn(editorCmd ' "' root '"', {cwd: root})
    }
}

class CrossRepoModule extends Module {
    _cfg := Map()
    _lastScanId := 0
    _cachedEntries := []

    __New() {
        this.name := "crossrepo"
        this.title := "Cross-Repo Status"
        this.defaultHotkey := "^!+g"
    }

    Init(cfg) {
        if (cfg is Map)
            this._cfg := cfg
    }

    Invoke(ctx) {
        if !IsObject(ctx)
            ctx := ContextDetect.Capture()

        repos := CrossRepoService.DiscoverRepos(this._cfg)
        if (repos.Length = 0) {
            Overlay.Show((q, c) => [Item({id: "no-repos", title: "No repositories configured", subtitle: "Add 'repos' or 'scan_dirs' under modules.crossrepo in config.json", tag: "git"})], ctx)
            return
        }

        if (this._lastScanId != 0)
            CrossRepoService.CancelScan(this._lastScanId)

        maxC := this._cfg.Has("max_concurrency") ? Integer(this._cfg["max_concurrency"]) : 4
        this._cachedEntries := []
        this._lastScanId := CrossRepoService.StartScan(
            repos,
            maxC,
            "",
            (entries, cancelled) => (this._cachedEntries := entries)
        )

        ; Also build initial synchronous items if fast, or show live items
        entries := CrossRepoService.ScanAll(repos)
        items := this.BuildItems(entries, repos)
        Overlay.Show((q, c) => items, ctx, {placeholder: "Cross-Repo Status (" repos.Length " repos)...", preview: true})
    }

    BuildItems(entries, repos := "") {
        if (repos = "") {
            repos := []
            for e in entries
                repos.Push(e.root)
        }

        items := [
            Item({
                id: "fetch-all",
                title: "Fetch All Repositories (" repos.Length ")",
                subtitle: "Run git fetch --all --prune across all configured repos",
                tag: "action",
                actions: [{key: "Enter", label: "Fetch All", run: (it, c) => CrossRepoService.FetchAll(repos)}]
            })
        ]

        for e in entries {
            st := e.status
            badges := []
            if (e.dirty > 0)
                badges.Push(e.dirty " dirty")
            if (st.behind > 0)
                badges.Push("↓" st.behind)
            if (st.ahead > 0)
                badges.Push("↑" st.ahead)
            if (badges.Length = 0)
                badges.Push("clean")

            badgeStr := ""
            for idx, b in badges
                badgeStr .= (idx > 1 ? " | " : "") b

            rootPath := e.root
            items.Push(Item({
                id: "repo:" rootPath,
                title: e.name " [" st.branch "] — " badgeStr,
                subtitle: rootPath,
                detail: "Branch: " st.branch "`r`nStaged: " st.staged " | Unstaged: " st.unstaged " | Untracked: " st.untracked "`r`nAhead: " st.ahead " | Behind: " st.behind,
                tag: e.dirty > 0 ? "dirty" : (st.behind > 0 || st.ahead > 0 ? "sync" : "clean"),
                actions: [
                    {key: "Enter", label: "Open in Terminal", run: ((rp) => (it, c) => CrossRepoService.OpenInTerminal(rp))(rootPath)},
                    {key: "^o", label: "Open in Editor", run: ((rp) => (it, c) => CrossRepoService.OpenInEditor(rp))(rootPath)},
                    {key: "^f", label: "Fetch Repo", run: ((rp) => (it, c) => CrossRepoService.FetchRepo(rp))(rootPath)}
                ]
            }))
        }
        return items
    }
}
