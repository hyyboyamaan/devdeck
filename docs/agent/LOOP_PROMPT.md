You are executing ONE automated iteration of the `devdeck` build loop.

## Ground Rules
- Work on **exactly one** slice per iteration. Do not batch multiple slices.
- Read `docs/agent/GENERAL.md`, `docs/agent/CONTEXT.md`, `docs/agent/FAILED.md`, `docs/agent/HANDOFF.md`, and `docs/agent/state.json`.
- Never repeat an approach already listed as failed in `docs/agent/FAILED.md` unless you explicitly document why conditions changed.
- Do not weaken, skip, or delete existing checks/tests just to pass.

## Execution Steps
1. Find the slice matching `current_slice` in `docs/agent/state.json` (if it is already `"done"`, pick the first `"pending"` slice and update `current_slice`).
2. Increment `attempts` for that slice in `docs/agent/state.json`.
3. Open and read that slice's Markdown file in `docs/agent/slices/` and `docs/agent/slices/INDEX.md` for context.
4. Implement only what is required for this slice.
5. Run objective verification (syntax/lint/tests in `tests/` and any relevant checks for `devdeck.ahk`, `core/`, `lib/`, `modules/`, `shell-integration/`).
6. **If verification passes:**
   - Set that slice's `status` to `"done"` in `docs/agent/state.json`.
   - Advance `current_slice` to the next `"pending"` slice (if any).
   - Update `docs/agent/HANDOFF.md` with what changed, files touched, and verification results.
   - Commit the slice cleanly in Git with message `feat(loop): complete <SLICE_ID>`.
7. **If verification fails:**
   - Append the failure, root cause hypothesis, and what not to retry to `docs/agent/FAILED.md`.
   - Update `docs/agent/HANDOFF.md` with the exact blocker.
   - If `attempts >= 3`, set `status` to `"blocked"` in `docs/agent/state.json` and stop.
   - Otherwise leave `status` as `"pending"` so the next iteration can retry.
8. If **every** slice in `state.json` has `status == "done"`, output `<PROMISE>COMPLETE</PROMISE>`.