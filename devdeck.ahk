#Requires AutoHotkey v2.0
#SingleInstance Force

DEVDECK_VERSION := "1.0.0"

; Enforce 64-bit
if (A_PtrSize != 8) {
    MsgBox("DevDeck requires AutoHotkey 64-bit.", "Error", "IconX")
    ExitApp
}

DllCall("SetThreadDpiAwarenessContext", "ptr", -4)

#Include "lib\JSON.ahk"
#Include "core\Json.ahk"
#Include "core\Log.ahk"
#Include "core\Config.ahk"
#Include "core\Exec.ahk"
#Include "core\ProcInfo.ahk"
#Include "core\Fuzzy.ahk"
#Include "core\Win.ahk"
#Include "core\Shell.ahk"
#Include "core\Uia.ahk"
#Include "core\ContextDetect.ahk"
#Include "core\Overlay.ahk"
#Include "core\Registry.ahk"
#Include "core\SettingsUI.ahk"
#Include "core\Dist.ahk"
#Include "core\Resilience.ahk"

Resilience.InstallOnError(true)

#Include "modules\ports\Ports.ahk"
#Include "modules\commanddeck\CommandDeck.ahk"
#Include "modules\clipforge\ClipForge.ahk"
#Include "modules\gitpulse\GitPulse.ahk"
#Include "modules\workspace\Workspace.ahk"
#Include "modules\snippetforge\SnippetForge.ahk"
#Include "modules\logtail\LogTail.ahk"
#Include "modules\docpeek\DocPeek.ahk"

Registry.Register(PortsModule())
Registry.Register(CommandDeckModule())
Registry.Register(ClipForgeModule())
Registry.Register(GitPulseModule())
Registry.Register(CrossRepoModule())
Registry.Register(WorkspaceModule())
Registry.Register(SnippetForgeModule())
Registry.Register(LogTailModule())
Registry.Register(DocPeekModule())
Registry.StartAll()

Persistent
