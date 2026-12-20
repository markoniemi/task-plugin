---
id: hard-coded-path-to-pull-request-md
status: done
priority: high
kind: bug
---

- `skills/task/SKILL.md`, the **`in_review`, with a request open** transition (about line 301), names `C:/Users/marko/Documents/Git/task-plugin/skills/task/references/pull-request.md`. Every other transition uses `${CLAUDE_PLUGIN_ROOT}`. On any other machine the agent is told to read a file that does not exist when it handles comments on a request.
- Fix: `${CLAUDE_PLUGIN_ROOT}/skills/task/references/pull-request.md`.
- A test in `tests/Test-Plugin.ps1` should assert that no skill file names an absolute path, so the next one fails the suite.

## How to review

- Read commit `3239fb0`: one line in `skills/task/SKILL.md`, the **`in_review`, with a request open** transition, now reads `${CLAUDE_PLUGIN_ROOT}/skills/task/references/pull-request.md` like every other pointer. The version goes to `0.23.1`.
- Read the new case `no skill file names an absolute path` in `tests/Test-Plugin.ps1`. It scans every `*.md` under `skills/` for a drive letter (`C:/`, `C:\`) or `/Users/` or `/home/`.
- Run `powershell -NoProfile -File tests\Test-Plugin.ps1`: expect `passed 92, failed 0, skipped 0`. Run and seen.
- Prove the guard bites: `git checkout 3239fb0~1 -- skills/task/SKILL.md`, run the suite, expect `FAIL  no skill file names an absolute path` quoting `C:/Users/marko/Documents/Git/task-plugin`, then `git checkout HEAD -- skills/task/SKILL.md`. I ran the same check by stashing the fix before it was committed, not with these exact commands.
- Then update and reload the plugin (`/plugin`, `/reload-plugins`): the cached 0.22.0 copy still carries the old path.
