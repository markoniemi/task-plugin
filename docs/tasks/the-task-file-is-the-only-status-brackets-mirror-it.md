---
id: the-task-file-is-the-only-status-brackets-mirror-it
status: cancelled
priority: medium
kind: task
branch: task/the-task-file-is-the-only-status-brackets-mirror-it
---

The Backlog mirror rule says a human's bracket change is copied into the task file.
That makes the brackets a second source of truth, and it is not how humans work: the
human always sets the task file, and the brackets drift when nobody picks the task up.

- The task file is the only place a human sets `status` or `priority`.
- The brackets are a mirror. Whenever the agent touches the backlog, it rewrites the
  brackets from the file. A bracket edit is overwritten, not copied.
- Creating a task still takes `status` and `priority` from the entry's brackets, since
  the entry is the only source before a file exists. After that the file wins.
- Keep the kind rule: a changed heading prefix is still reported as a mismatch and
  stopped on, because a branch name is fixed once it exists.
- Depends on nothing here. The factory side is `bracket mirror follows the task file`
  in `dark-factory-plugin`, which implements the rewrite.
- Verification: a test that edits a bracket by hand and asserts the mirror step
  rewrites it from the file.

# How to review

base: up to date

1. Branch `task/the-task-file-is-the-only-status-brackets-mirror-it`, diff against `main`: the **Backlog mirror** bullet in `skills/task/SKILL.md` (bullet 2 now says the brackets are rewritten from the file, not copied); the two README lines that told a human to edit the brackets, in `docs/tasks/README.md` and `skills/init/templates/README.md`; the test case `a bracket edit is overwritten from the task file, never copied into it`; `plugin.json` at 0.21.0.
2. Run `powershell -NoProfile -File tests\Test-Plugin.ps1` on the branch: passed 90, failed 0. Run by the agent.
3. Budgets raised in the same commit as the rule: `SKILL.md` 15900 → 16100, whole protocol 25800 → 26000. Each is the size the rule adds.
4. Not verified: a human edits a bracket on a real backlog and the next pass rewrites it. The test only checks the wording, not the behaviour, and the mirror step runs in the agent, not in a script here.
5. The factory side, `bracket mirror follows the task file` in `dark-factory-plugin`, is not changed here.
