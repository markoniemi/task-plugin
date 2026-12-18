---
id: workflow-skills
status: plan_review
priority: high
kind: task
---

- is there any benefit of explicitly calling documentation, implementation and review skills during workflow? Or if those skills exist, they will be called anyway? Does task plugin do any review phase?

# Implementation Plan

## Answers from the protocol as it stands

- **The plugin has no review phase of its own.** The only review is the human's:
  `in_review` → `approved` is human-only. The agent's last step is `in_progress` →
  `in_review`, which writes `## How to review` and stops. `implementing.md` says it
  outright: no later step audits the documentation.
- **The protocol names no other skill.** A search of `skills/` for `superpowers`,
  `review`, `TDD`, `test-driven` and `writing-plans` finds nothing. So a
  documentation, implementation or review skill runs only if the harness's own skill
  matching picks it up. The plugin neither requires nor forbids it.
- **Benefit of naming one:** determinism. Unnamed, whether a test-first or self-review
  pass happens depends on what the session matches. Two agents working the same
  backlog can behave differently.
- **Cost of naming one:** each named step is a new step in the state machine, and an
  agent review before `in_review` would sit beside the human gate, not replace it. The
  `SKILL.md` budget (17000 bytes) caps how much floor cost can be added.

## Options

1. **Leave it unnamed.** Add one sentence to `SKILL.md` or `implementing.md` saying
   the plugin has no review phase and that extra skills are the harness's choice.
   Docs only.
2. **Name a self-check the agent runs, with no external skill named.** Before setting
   `in_review`, the agent runs the unit tests, reads its own diff against the plan,
   and checks that the docs the change makes wrong are updated. The result goes in
   `## How to review`. The human gate stays where it is.
3. **Name external skills by name** (for example a test-driven or review skill). This
   couples the protocol to a plugin a project may not have. Not recommended.

**Recommendation: option 2**, in its narrow form. The protocol already says to write
unit tests and docs; an explicit self-check closes the gap without a new status and
without naming anything outside the plugin.

## Steps for option 2

1. `skills/task/references/implementing.md`, `in_progress` → `in_review`: add the
   self-check before `in_review` is set, and record its result in `## How to review`.
2. `skills/task/SKILL.md`: one line in the Transitions index if the index needs it.
   Watch the 17000-byte budget.
3. `tests/Test-Plugin.ps1`: one case asserting `implementing.md` names the self-check,
   and one asserting that no skill file names an external skill.
4. `docs/tasks/README.md`, only if it describes the review step.
5. Bump `.claude-plugin/plugin.json`, reload the plugin, run the suite.

## Open questions for a human

- Option 1, 2 or 3?
- With `create_pull_request` on, a red check keeps a task at `in_progress`. Should a
  failing self-check do the same, or only be recorded for the human to see?
- Is review meant to be the human's alone, always? If yes, option 1 is the answer and
  steps 1–5 are not needed.
