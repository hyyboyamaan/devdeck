#Requires AutoHotkey v2.0

; ============================================================
; P3-05 JSON -> Types, JWT & Timestamp Tests
; ============================================================

#Include "..\modules\clipforge\transforms\TypesJwtTime.ahk"

Test_P305_JsonToTypes() {
    sample := '[{"id": 1, "name": "Alice"}, {"id": 2, "name": "Bob", "bio": "dev"}]'

    ts := CodeGenTransforms.JsonToTypes(sample, "ts", "User")
    Assert.True(InStr(ts, "export interface UserItem {") > 0, "Emits TS interface")
    Assert.True(InStr(ts, "bio?: string | null;") > 0, "Detects optional/nullable field across array elements")

    go := CodeGenTransforms.JsonToTypes('{"user_id": 42}', "go", "Event")
    Assert.True(InStr(go, 'UserId int64 ' Chr(96) 'json:"user_id"' Chr(96)) > 0, "Emits Go struct with json tag")

    py := CodeGenTransforms.JsonToTypes('{"user_id": 42}', "py", "Event")
    Assert.True(InStr(py, "@dataclass") > 0 && InStr(py, "user_id: int") > 0, "Emits Python dataclass")

    rs := CodeGenTransforms.JsonToTypes('{"user_id": 42}', "rs", "Event")
    Assert.True(InStr(rs, "#[derive(Serialize, Deserialize)]") > 0 && InStr(rs, "user_id: i64,") > 0, "Emits Rust struct")
}

Test_P305_JwtAndTimestamps() {
    tok := "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0IiwiaWF0IjoxNzAwMDAwMDAwfQ.sig"
    dec := CodeGenTransforms.JwtDecode(tok)
    Assert.True(InStr(dec, '"alg"') > 0 && InStr(dec, '"HS256"') > 0, "Decodes JWT header")
    Assert.True(InStr(dec, "2023-11-14T22:13:20Z") > 0, "Renders iat claim as UTC ISO")
    Assert.True(InStr(dec, "NOT verified") > 0, "States signature not verified")

    ts := CodeGenTransforms.TimestampConvert("1700000000")
    Assert.True(InStr(ts, "2023-11-14T22:13:20Z") > 0, "Converts Unix seconds to UTC ISO")
    Assert.True(InStr(ts, "1700000000000") > 0, "Includes Unix ms")
}

Test("P3-05 JSON -> TS/Go/Py/Rust types", Test_P305_JsonToTypes)
Test("P3-05 JWT decode & timestamp convert", Test_P305_JwtAndTimestamps)
