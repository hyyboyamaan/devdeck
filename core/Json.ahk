#Requires AutoHotkey v2.0

; JSON facade (slice P0-02). The parser/serializer is the vendored
; lib/JSON.ahk (class JSON, thqby/ahk2_lib, MIT) — this file is the seam,
; so the library can be swapped by changing the include in the entry point.
; Call conventions are fixed here: objects parse to Maps; JSON true/false
; become 1/0 (keepbooltype=false).
Json_Parse(text) {
    return JSON.parse(text, false, true)
}

Json_Stringify(obj) {
    return JSON.stringify(obj)
}
