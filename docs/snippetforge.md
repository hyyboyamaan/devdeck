# SnippetForge

SnippetForge parses VS Code `.code-snippets` and language-specific JSON/JSONC snippet files, filters them by the active editor/terminal language (`Context.language`), and expands them into any Windows application.

## Expansion Engine & Limitations

- **Clipboard-backed insertion:** Expanded text is inserted via `^v` with `ClipboardAll()` save/restore.
- **Tab-stop navigation:** Active only while the target window (`hwnd`) remains focused (`Tab` -> next stop, `Shift+Tab` -> previous stop, `Esc` -> end session, `$0` -> final stop and end session).
- **Caret offset math:** Caret moves (`{Left n}` / `{Right n}` + `+{Right m}`) are computed from the parsed snippet text. If the user types extra characters inside a tab stop before pressing `Tab`, subsequent stop offsets may drift in editors without UIA/LSP integration.
- **Mirrored tab stops:** Initial expansion populates mirrored stops with the default text; live keystroke mirroring during typing is not performed across arbitrary apps.
- **Per-app newline/indent profiles:** Editors with auto-indent (VS Code, JetBrains) and plain editors (Notepad) are handled via `SnippetExpander.AppProfile(exe)`.
