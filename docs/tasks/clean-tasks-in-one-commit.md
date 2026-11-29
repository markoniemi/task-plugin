---
id: clean-tasks-in-one-commit
status: done
priority: high
kind: task
branch: task/clean-tasks-in-one-commit
---

No need to create a commit from each task when running clean tasks.

No `# Implementation Plan` section: the entry was set to `planned` with none, which
waives the plan.

## Result

`skills/clean-tasks/SKILL.md` now asks for **one commit** for the whole cleanup,
however many tasks it covers, with a message naming the tasks it deleted — in
place of one commit per task. The reason is written beside it: deleting a spent
record is not a change to the project, so a commit per task buys nothing and a
long cleanup buries the history it is tidying. The one exception stays explicit —
writing a missing rule down *is* a change, and goes in its own commit before the
deletion commit.

`README.md`'s command table and `docs/tasks/README.md` said "one commit each" and
now say one commit. `skills/init/templates/README.md` never mentioned commits, so
it is untouched. `version` is `0.11.0`.

## How to review

1. Run the suite: `powershell -NoProfile -File tests\Test-Plugin.ps1` → `passed
   71, failed 0, skipped 0`. It was 70; the new case is
   `clean-tasks is one commit for the whole cleanup`, which also fails if either
   README drifts back to "one commit each".
2. Read `skills/clean-tasks/SKILL.md` — the line above the numbered steps, and the
   paragraph after step 3. The numbered steps themselves are unchanged: the check
   that a rule survives, the file deletion, the entry removal.
3. `git show --stat task/clean-tasks-in-one-commit~1` for the rest — the two
   READMEs, the manifest, this task file.
4. Already seen in this session, before the change: the previous cleanup made four
   commits, one per task, and they were squashed into `0597433` by hand afterwards.
   That is the shape this change removes.
5. Not run: the new wording end to end. Proving it needs a `done` or `cancelled`
   task to clean, and after this cleanup there are none — the next
   `/task:clean-tasks` is the proof.
