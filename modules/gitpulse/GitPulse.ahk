#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK GITPULSE MODULE - QUICK PANEL & ACTIONS
; ============================================================

#Include "Git.ahk"
#Include "AmbientWidget.ahk"
#Include "CrossRepo.ahk"

class GitPulseModule extends Module {
    static _DESTRUCTIVE_OPS := Map(
        "force-push", true,
        "hard-reset", true,
        "delete-branch", true,
        "discard-changes", true
    )

    _enableDestructive := false
    _commitTemplates := ["feat: ", "fix: ", "chore: ", "docs: ", "refactor: ", "test: "]

    __New() {
        this.name := "gitpulse"
        this.title := "GitPulse"
        this.defaultHotkey := "^!g"
    }

    Init(cfg) {
        if (cfg is Map) {
            if cfg.Has("enable_destructive")
                this._enableDestructive := !!cfg["enable_destructive"]
            if (cfg.Has("commit_templates") && cfg["commit_templates"] is Array)
                this._commitTemplates := cfg["commit_templates"]
        }
    }

    Invoke(ctx) {
        if !IsObject(ctx)
            ctx := ContextDetect.Capture()

        dir := ctx.projectRoot != "" ? ctx.projectRoot : ctx.cwd
        root := dir != "" ? GitService.RepoRoot(dir) : ""
        if (root = "") {
            Overlay.Show((q, c) => [Item({id: "no-repo", title: "No Git repository detected", subtitle: "Focus a terminal or editor inside a git repo", tag: "git"})], ctx)
            return
        }

        items := this.BuildItems(root)
        Overlay.Show((q, c) => items, ctx, {placeholder: "GitPulse (" root ")...", preview: true})
    }

    BuildItems(root) {
        st := GitService.Status(root, false)
        diffTxt := GitService.Diff(root, false)
        stagedTxt := GitService.Diff(root, true)
        previewDiff := (diffTxt != "" ? "=== Unstaged Diff ===`r`n" diffTxt : "")
            . (stagedTxt != "" ? "`r`n=== Staged Diff ===`r`n" stagedTxt : "")
        if (previewDiff = "")
            previewDiff := "Working tree clean on " st.branch

        items := [
            Item({id: "commit", title: "Commit...", subtitle: "Stage & commit changes (" st.staged " staged, " st.unstaged " unstaged)", detail: previewDiff, tag: "git", actions: [{key: "Enter", label: "Commit", run: (it, c) => this._PromptCommit(root)}]}),
            Item({id: "push", title: "Push", subtitle: "git push (" st.ahead " ahead)", detail: previewDiff, tag: "git", actions: [{key: "Enter", label: "Push", run: (it, c) => this._RunWithNotify(root, "push")}]}),
            Item({id: "pull", title: "Pull", subtitle: "git pull (" st.behind " behind)", detail: previewDiff, tag: "git", actions: [{key: "Enter", label: "Pull", run: (it, c) => this._RunWithNotify(root, "pull")}]}),
            Item({id: "fetch", title: "Fetch", subtitle: "git fetch --all --prune", detail: previewDiff, tag: "git", actions: [{key: "Enter", label: "Fetch", run: (it, c) => this._RunWithNotify(root, "fetch --all --prune")}]}),
            Item({id: "new-branch", title: "New Branch...", subtitle: "Create and switch to a new branch", tag: "branch", actions: [{key: "Enter", label: "Create", run: (it, c) => this._PromptNewBranch(root)}]}),
            Item({id: "stash-push", title: "Stash Push", subtitle: "Stash working changes", tag: "stash", actions: [{key: "Enter", label: "Stash", run: (it, c) => GitPulseModule.StashPush(root)}]}),
            Item({id: "stash-pop", title: "Stash Pop", subtitle: "Apply and drop latest stash", tag: "stash", actions: [{key: "Enter", label: "Pop", run: (it, c) => GitPulseModule.StashPop(root)}]}),
            Item({id: "open-pr", title: "Open PR / MR Page", subtitle: "Open compare/PR page in browser", tag: "web", actions: [{key: "Enter", label: "Open", run: (it, c) => this._OpenRemote(root, st.branch, true)}]}),
            Item({id: "open-remote", title: "Open Repo on Remote", subtitle: "Open remote URL in browser", tag: "web", actions: [{key: "Enter", label: "Open", run: (it, c) => this._OpenRemote(root, st.branch, false)}]})
        ]

        for b in GitService.Branches(root) {
            bName := b.name
            items.Push(Item({
                id: "branch:" bName,
                title: (b.current ? "* " : "") "Switch to " bName,
                subtitle: b.current ? "Current branch" : "Branch",
                detail: previewDiff,
                tag: "branch",
                actions: [{key: "Enter", label: "Switch", run: ((br) => (it, c) => this._SwitchBranchInteractive(root, br))(bName)}]
            }))
        }

        if (this._enableDestructive) {
            items.Push(Item({id: "hard-reset", title: "[DANGER] Hard Reset (HEAD)", subtitle: "Discard all uncommitted changes", tag: "danger", actions: [{key: "Enter", label: "Reset", run: (it, c) => this._ConfirmAndRunDestructive(root, "hard-reset", "reset --hard HEAD")}]}))
        }
        return items
    }

    ; --------------------------------------------------------
    ; SERVICE ACTIONS (tested against temp git repos)
    ; --------------------------------------------------------
    static SwitchBranch(root, branch, stashFirst := false) {
        if (stashFirst)
            GitService._RunGit(root, 'stash push -m "DevDeck auto-stash"')
        res := GitService._RunGit(root, 'checkout "' branch '"')
        GitService.ClearCache()
        return res
    }

    static CreateBranch(root, name) {
        res := GitService._RunGit(root, 'checkout -b "' name '"')
        GitService.ClearCache()
        return res
    }

    static CommitChanges(root, message, stageAll := false) {
        if (stageAll)
            GitService._RunGit(root, "add -A")
        res := GitService._RunGit(root, 'commit -m "' StrReplace(message, '"', '\"') '"')
        GitService.ClearCache()
        return res
    }

    static StashPush(root, msg := "") {
        args := msg != "" ? ('stash push -m "' msg '"') : "stash push"
        res := GitService._RunGit(root, args)
        GitService.ClearCache()
        return res
    }

    static StashPop(root, ref := "") {
        args := ref != "" ? ("stash pop " ref) : "stash pop"
        res := GitService._RunGit(root, args)
        GitService.ClearCache()
        return res
    }

    static StashApply(root, ref := "") {
        args := ref != "" ? ("stash apply " ref) : "stash apply"
        res := GitService._RunGit(root, args)
        GitService.ClearCache()
        return res
    }

    static IsDestructiveOp(opName) {
        return this._DESTRUCTIVE_OPS.Has(StrLower(String(opName)))
    }

    static VerifyDestructiveConfirmation(opName, typedText, enabledInCfg := false) {
        if (!enabledInCfg)
            return false
        if !this.IsDestructiveOp(opName)
            return true
        return Trim(typedText) == "CONFIRM"
    }

    ; --------------------------------------------------------
    ; INTERACTIVE PROMPTS
    ; --------------------------------------------------------
    _SwitchBranchInteractive(root, branch) {
        st := GitService.Status(root, false)
        stashFirst := false
        if (st.staged + st.unstaged > 0) {
            r := MsgBox("Working tree is dirty. Stash changes before switching to '" branch "'?", "GitPulse", "YesNoCancel Icon?")
            if (r = "Cancel")
                return
            stashFirst := (r = "Yes")
        }
        res := GitPulseModule.SwitchBranch(root, branch, stashFirst)
        if (res.exitCode != 0)
            MsgBox("Switch failed: " res.stderr, "GitPulse", "Icon!")
    }

    _PromptNewBranch(root) {
        ib := InputBox("New branch name:", "GitPulse - New Branch", "w360 h120")
        if (ib.Result = "OK" && Trim(ib.Value) != "") {
            res := GitPulseModule.CreateBranch(root, Trim(ib.Value))
            if (res.exitCode != 0)
                MsgBox("Create branch failed: " res.stderr, "GitPulse", "Icon!")
        }
    }

    _PromptCommit(root) {
        defaultMsg := this._commitTemplates.Length > 0 ? this._commitTemplates[1] : ""
        ib := InputBox("Commit message (prefix templates: feat:, fix:, chore:):", "GitPulse - Commit", "w440 h130", defaultMsg)
        if (ib.Result != "OK" || Trim(ib.Value) = "")
            return
        r := MsgBox("Stage all changes (git add -A) before committing?`n(No = commit staged-only)", "GitPulse", "YesNoCancel Icon?")
        if (r = "Cancel")
            return
        res := GitPulseModule.CommitChanges(root, Trim(ib.Value), r = "Yes")
        if (res.exitCode != 0)
            MsgBox("Commit failed: " res.stderr, "GitPulse", "Icon!")
    }

    _RunWithNotify(root, gitArgs) {
        try TrayTip("Running git " gitArgs "...", "GitPulse", 1)
        res := GitService._RunGit(root, gitArgs, 20000)
        GitService.ClearCache()
        if (res.exitCode = 0) {
            try TrayTip("git " gitArgs " succeeded.", "GitPulse", 1)
        } else {
            MsgBox("git " gitArgs " failed:`n" res.stderr, "GitPulse", "Icon!")
        }
    }

    _OpenRemote(root, branch, prMode) {
        url := GitService.RemoteUrl(root)
        if (url = "") {
            MsgBox("No 'origin' remote found.", "GitPulse", "Iconi")
            return
        }
        target := prMode ? GitService.BuildPrUrl(url, branch) : RegExReplace(url, "\.git$", "")
        try Run(target)
    }

    _ConfirmAndRunDestructive(root, opName, gitArgs) {
        ib := InputBox("Type CONFIRM to execute destructive op (" opName "):", "GitPulse - Danger", "w380 h130")
        if (ib.Result != "OK" || !GitPulseModule.VerifyDestructiveConfirmation(opName, ib.Value, this._enableDestructive))
            return
        GitService._RunGit(root, gitArgs)
        GitService.ClearCache()
    }
}
