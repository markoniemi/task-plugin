---
id: state-for-plan-review
status: planned
priority: medium
kind: task
branch: task/state-for-plan-review
---

- ai moves task from planning to planned. Running /next-task starts that task. Would it be safer if there was some state for plan review, and human change state to planned?

# Implementation Plan

## The hole this closes

`planned` carries two meanings today:

* the AI wrote a plan and is waiting for a human to verify it (`planning` ->
  `planned`), and
* a human cleared the task to implement, whether they verified a plan or waived
  planning by setting `planned` with no plan section.

Nothing in the task file tells the two apart. `planned` -> `in_progress` reads
every plan section as "one a human verified", so `/task:task <name>` on a task the
AI has just planned implements an unverified plan, with no human step in between.
Only the `next-task` skill is safe from it, and only by accident: it skips entries
that already have a `file:` line.

## The change

Add one status, `plan_review`, between `planning` and `planned`:

* `planning` -> `plan_review` — the AI appends `# Implementation Plan`, sets
  `plan_review`, and stops. This replaces today's `planning` -> `planned`.
* `plan_review` -> `planned` or `planning` — human only. `planned` accepts the
  plan; `planning` sends it back for a rewrite. `draft` stays available as today.
* `planned` -> `in_progress` — unchanged, and now true: `planned` is only ever set
  by a human, so it always means cleared to implement, with a plan or without one.

`plan_review` mirrors `in_review`: AI-set, human-cleared, and the AI never sets the
status that follows it.

## Steps

1. `skills/task/SKILL.md` — add `plan_review` to the `status:` enum; rewrite the
   `planning` -> `planned` transition as `planning` -> `plan_review`; add the
   `plan_review` -> `planned` | `planning` transition as human-only; in
   `planned` -> `in_progress`, drop "a plan a human verified" in favour of
   "`planned` is human-set, so implement it"; check the `cancelled` paragraph
   ("from every status but `done`") still reads correctly.
2. `skills/next-task/SKILL.md` — step 3 of **Then**: "a plan you wrote waits at
   `planned`" becomes "waits at `plan_review`".
3. `skills/clean-tasks/SKILL.md:28` — mentions `planned` -> `in_progress` only;
   confirm it needs no change.
4. `skills/init/templates/Tasks.md:40-43` — the status list a new project gets:
   add `plan_review`, and re-word `planned` as human-set.
5. `docs/tasks/README.md:103,110,124-127` — the pipeline diagram and the "who moves
   what" paragraphs.
6. `README.md:61-75` — the status chain, the "a human moves" sentence, and the
   "whether a plan is required is the status" paragraph.
7. `tests/Test-Plugin.ps1` — the five status lists (lines 136, 291, 574, 591, 611,
   972) take the new name; the `planning` -> `planned` transition test around line
   863-878 becomes a `planning` -> `plan_review` test; add a guard that
   `plan_review` is human-only out, as `in_review` has.
8. `.claude-plugin/plugin.json` — bump `version`.
9. Run `powershell -NoProfile -File tests\Test-Plugin.ps1`.

## Open questions

1. **The name.** `plan_review` is the proposal, for the symmetry with `in_review`.
   Jira's nearest equivalent is a custom "In Review" step on the plan, so there is
   no standard name to borrow. Alternatives: `plan_in_review`, `review_plan`.
2. **Migration.** A task file sitting at `planned` right now may be either meaning.
   The proposal is to do nothing — this repository has none, and a project that
   does can be fixed by hand. Confirm that is acceptable rather than a documented
   migration note.
3. **Is one status enough?** The same ambiguity does not exist at `in_review`,
   because the AI never sets `approved`. With `plan_review` added, no AI-set status
   is also a human clearance. Confirm nothing else is wanted (for example a
   `changes_requested` equivalent for plans, rather than reusing `planning`).
