# DevDeck Git Bash / MSYS2 prompt hook (cwd publishing + OSC 9;9)
# Install: add the following line to your ~/.bashrc:
#   source "/c/path/to/devdeck/shell-integration/bash.sh"

if [ -n "$__DEVDECK_HOOKED" ]; then
    return 0 2>/dev/null || exit 0
fi
__DEVDECK_HOOKED=1

__devdeck_winpid() {
    if [ -r "/proc/$$/winpid" ]; then
        cat "/proc/$$/winpid" 2>/dev/null
    else
        echo "$$"
    fi
}

__devdeck_cwd_dir() {
    local base=""
    if [ -n "$LOCALAPPDATA" ] && command -v cygpath >/dev/null 2>&1; then
        base="$(cygpath -u "$LOCALAPPDATA")"
    elif [ -n "$HOME" ]; then
        base="$HOME/AppData/Local"
    fi
    echo "$base/DevDeck/cwd"
}

__devdeck_prompt_hook() {
    local winpid cwd_dir target tmp win_path ts
    winpid="$(__devdeck_winpid)"
    [ -z "$winpid" ] && return 0

    if command -v cygpath >/dev/null 2>&1; then
        win_path="$(cygpath -w "$PWD" 2>/dev/null)"
    else
        win_path="$PWD"
    fi
    [ -z "$win_path" ] && return 0

    cwd_dir="$(__devdeck_cwd_dir)"
    mkdir -p "$cwd_dir" 2>/dev/null || return 0
    target="$cwd_dir/$winpid.txt"
    tmp="$target.tmp.$$"
    ts="$(date +%s%3N 2>/dev/null || echo "$(date +%s)000")"

    printf '%s\n%s\n' "$win_path" "$ts" > "$tmp" 2>/dev/null && mv -f "$tmp" "$target" 2>/dev/null

    if [ -t 1 ]; then
        printf '\033]9;9;"%s"\033\\' "$win_path"
    fi
}

__devdeck_cleanup() {
    local winpid cwd_dir
    winpid="$(__devdeck_winpid)"
    cwd_dir="$(__devdeck_cwd_dir)"
    [ -n "$winpid" ] && rm -f "$cwd_dir/$winpid.txt" 2>/dev/null
}

case ";${PROMPT_COMMAND:-};" in
    *";__devdeck_prompt_hook;"*) ;;
    *) PROMPT_COMMAND="__devdeck_prompt_hook${PROMPT_COMMAND:+;$PROMPT_COMMAND}" ;;
esac

trap '__devdeck_cleanup' EXIT
