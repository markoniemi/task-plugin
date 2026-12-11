---
id: bring-the-branch-up-to-date-with-main-before-review
status: done
priority: medium
kind: task
branch: task/bring-the-branch-up-to-date-with-main-before-review
---

Moved here from the dark-factory project's `merge master` entry.

- The problem is structural. With `commit_state_changes` on, every status change is a commit on `main`, so `main` moves on every pass. A task branch cut earlier is behind `main` by the time its review runs. This already happened: a request was cut from `main`, `origin/main` gained a commit touching the same four files, and the request conflicted.
- The consequence is worse than the conflict. The AI review reads `main...<branch>` and the checks run on the branch alone, so a clean review and green checks can describe code that will not land.
- Decision: before the AI review, on the route into `in_review`, merge `main` into the branch when `main` has moved since the branch was cut (`git merge-base --is-ancestor main <branch>` fails). Merge, not rebase: a rebase rewrites a branch that may already be pushed, and the protocol forbids rewriting history.
- Record it in `## AI review`: `base: main moved, merged <sha>`, or `base: up to date`. The line exists whenever the phase runs.
- Not a config key. The behaviour is what makes the review honest; a switch would review code that will not land.
- With no branch (`create_branch` off) there is nothing to merge: the work is already on `main`.
- A conflict stops the step. `git merge --abort`, leave the task where it is, and name the conflicting files. The protocol's git-error rule covers it.
- Answered in the dark-factory plan — merge only when `main` moved, not always (an always-merge adds an empty merge commit to every task); a conflict stops the pass, not just the task.
- Open: the protocol's **Lazy branches** section says nothing about a branch's base. This entry adds that rule, in the `in_progress` → `in_review` transition. Check `skills/task/references/implementing.md` first so the rule is not written twice.
- Verification: `git merge-base --is-ancestor main <branch>` already reports stale bases in the wild. A throwaway branch proves the merge path: cut it, add a commit on `main`, run the step, and confirm both a clean merge and an abort on a conflicting pair.

# How to review

base: main moved, merged 328b4ba

1. Branch `task/bring-the-branch-up-to-date-with-main-before-review`, diff against `main`: read `skills/task/references/implementing.md`, the paragraph before `Either way, append a ## How to review` — the base rule. Only that file and `tests/Test-Plugin.ps1` (the new case `the route into in_review brings the branch up to date with main`) carry the change; `plugin.json` is bumped to 0.19.0.
2. Run `powershell -NoProfile -File tests\Test-Plugin.ps1` on the branch: passed 88, failed 0. Run by the agent; not re-run by a human.
3. Throwaway repo check, run by the agent: a branch behind `main` reports `merge-base --is-ancestor` exit 1, `git merge main` completes cleanly, and a conflicting pair stops with `CONFLICT (add/add)`, the conflicting file named, and `git merge --abort` leaves the tree clean. Repeat it if you want to see it yourself.
4. The branch carries one merge commit from `main` (`328b4ba`), which brings the bookkeeping for `in_progress` in with it. The squash merge will not change `docs/tasks` relative to `main`.
5. Not run: the rule on a real request. There is no `## AI review` section in this protocol; the base line is recorded here instead, which is a deviation from the entry's wording, see the report.
