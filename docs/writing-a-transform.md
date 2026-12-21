# Writing a ClipForge Transform

ClipForge transforms are single AutoHotkey v2 `.ahk` files. Built-in transforms live in `modules/clipforge/transforms/`, and user transforms can be dropped into:

```
%APPDATA%\DevDeck\transforms\
```

After adding a file, click **Reload** in the DevDeck tray menu.

## Transform Contract

Each transform file calls `TransformRegistry.Register({...})` with:

- `id`: unique string (e.g. `"my-reverse"`)
- `title`: display name
- `group`: category (e.g. `"Encoding"`, `"Text"`, `"JSON"`)
- `description`: short one-line summary
- `accepts(text) -> Float`: relevance score `0.0..1.0`
- `run(text, opts?) -> {text, error}`: returns transformed text or an error message

## Template

```ahk
#Requires AutoHotkey v2.0

TransformRegistry.Register({
    id: "reverse-lines",
    title: "Reverse Lines",
    group: "Text",
    description: "Reverse the line order of the input text",
    accepts: (text) => InStr(text, "`n") ? 0.6 : 0.2,
    run: (text, opts := "") => (
        lines := StrSplit(StrReplace(text, "`r`n", "`n"), "`n"),
        out := "",
        loop lines.Length {
            i := lines.Length - A_Index + 1
            out .= (A_Index > 1 ? "`r`n" : "") lines[i]
        },
        {text: out, error: ""}
    )
})
```
