
#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK JSON FACADE
; ============================================================
;
; Purpose:
;   Provide a stable JSON interface independent of the
;   underlying JSON implementation.
;
; Backend:
;   lib/JSON.ahk
;   thqby/ahk2_lib (MIT)
;
; Public API:
;   Json_Parse(text)
;   Json_Stringify(obj)
;
; Conventions:
;   - JSON objects deserialize into Maps.
;   - JSON arrays deserialize into Arrays.
;   - JSON true/false deserialize into 1/0.
;
; ============================================================


; ------------------------------------------------------------
; 1. JSON PARSING
; ------------------------------------------------------------

Json_Parse(text) {
    return JSON.parse(text, false, true)
}


; ------------------------------------------------------------
; 2. JSON SERIALIZATION
; ------------------------------------------------------------

Json_Stringify(obj) {
    return JSON.stringify(obj)
}
