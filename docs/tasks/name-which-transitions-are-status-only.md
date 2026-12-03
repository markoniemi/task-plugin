---
id: name-which-transitions-are-status-only
status: draft
priority: low
kind: task
branch: task/name-which-transitions-are-status-only
---

- `commit_state_changes` on means a **status-only** change — the task file's `status` and the brackets that mirror it, and nothing else — is a commit of its own. The protocol says that, but never says which transitions are status-only, so the reader has to work it out per transition.
- Evidence it is too implicit: implementing `where task state lives` I committed `planning` → `planned` and `approved` → `done` as status-only when both carry content (the plan section, and the merge), which made that task nine commits on `main` where five would have done.
- Say it transition by transition in **Where the state lives** or beside each transition: `planned` → `in_progress` and `in_review` → `approved` are status-only; `planning` → `planned`, `in_progress` → `in_review` and `approved` → `done` always carry content, so the flip rides that commit even with the key on.
- A test should assert the protocol names them, since the cost of getting it wrong is silent commit noise rather than a failure.
