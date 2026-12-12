---
id: push-main-branch
status: done
priority: high
kind: task
---

- Evidence: in interface-log the factory stopped at every request. Opening one pushes the task branch, and that branch carries every unpushed `main` commit under it, so the request diff is polluted. The factory rules say a pass never pushes `main`, so it cannot reach `in_review` unattended while `main` has state commits. A human had to push `main` by hand each time.
- Options: (1) when a request is opened, the factory pushes `main` first, fast-forward only, then the branch; (2) cut task branches from `origin/<main_branch>` and cherry-pick only the code commits, so `main` never needs a push. Option 1 is simpler; option 2 keeps the human gate on `main`.
- Decide whether "pushing `main` is the human's" is a deliberate review gate. If it is, option 2. If not, option 1.
- Verification: a pass with unpushed state commits on `main` reaches `in_review` with a request whose diff contains only the task's code.

# How to review

Option 2 chosen. This repo has `create_branch: false`, so the change was made on `main`
itself, not on a task branch.

1. `skills/task/SKILL.md`, **Lazy branches**: the branch starts at `origin/<main_branch>`
   when the remote has it, else at local `<main_branch>`. Fetch first.
2. `skills/task/references/implementing.md`, the base check: compares and merges
   `origin/<main_branch>`, not local `main`. Local status commits are not merged in.
3. `tests/Test-Plugin.ps1`: two assertions updated to the new commands, one new assertion
   that Lazy branches names `origin/<main_branch>`. Suite: 91 passed, 0 failed, run by the
   agent.
4. `plugin.json` at 0.23.0. Budgets raised: `SKILL.md` 16600 → 17000, whole protocol
   28200 → 28500.
5. Deviation from the plan: the cut-point rule is in **Lazy branches** in `SKILL.md`, not in
   `implementing.md`, because that section owns branch creation. `implementing.md` holds the
   base check only.
6. Not run: a request opened from a branch cut from `origin/main`. This repo has no
   request-enabled setup. The factory side is a separate backlog entry in
   `dark-factory-plugin`.

# Implementation Plan

## What the remote shows today

`origin/main` is at `fb49079`, the same commit as local `main`, and nothing is ahead.
So the state commits that prompted this entry have been pushed by hand. The problem is
the next pass, not this one.

## Recommended option: 2

Option 2 needs no push at all. The branch is cut from `origin/<main_branch>`, the
commit that the remote already holds, and the code is written there. Task state is
never on a task branch, so nothing unpushed reaches the request diff. The request is
opened against `<main_branch>` as now, and the human still pushes `main` when they
merge.

## Steps for option 2

1. `skills/task/references/implementing.md`, **Lazy branches** and the first commit on a
   branch: the branch is created from `origin/<main_branch>` when the remote has it, and
   from local `<main_branch>` only when it does not.
2. `skills/task/references/implementing.md`, the base check: compare against
   `origin/<main_branch>` as well, so "main moved" means the remote moved.
3. `skills/task/references/pull-request.md`: the request opens from the branch, which
   now sits on `origin/<main_branch>`, so no state commit can reach it.
4. `tests/Test-Plugin.ps1`: one case asserting the branch is cut from `origin/<main_branch>`.
5. Bump `.claude-plugin/plugin.json`. Run the suite.

## Open questions for a human

- Option 1 or option 2? Option 1 means the agent pushes `main` on every request, which
  takes the push out of the human's hands. Option 2 keeps it there.
- The uncommitted `create_branch: false` in `docs/tasks/Tasks.md`: is it deliberate?
  This task was written without a `branch:` key because of it. If it is not deliberate,
  set it back to `true` and add `branch: task/push-main-branch`.
