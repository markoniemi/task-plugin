---
id: only-green-checks-reach-in-review
status: done
priority: medium
kind: task
branch: task/only-green-checks-reach-in-review
---

- The problem: a driver can set `in_review` while the request's checks are still red. A reviewer then gets a branch that does not build.
- The rule, for a project with `create_pull_request` on: `in_progress` → `in_review` requires every check green. A driver that stops with checks red leaves the task at `in_progress` and records `checks failing: <names>` in the task file. A driver that gives up for good may set `in_review` red, but only with that record, so the human sees it at the gate.
- The protocol says nothing about how many fix rounds a driver tries or where it counts them. That is the driver's business: the factory's budget and counter live in the factory, and the protocol never reads them.
- Result: a branch reaches `in_review` green, or red with the failure recorded.

# Implementation Plan

## Steps

1. `skills/task/references/implementing.md`, the `in_progress` → `in_review` section: add the gate from the rule above. Every check green before `in_review`. Red: stay `in_progress` and record `checks failing: <names>`. Red for good: `in_review` only with that record. Applies only when `create_pull_request` is on.
2. `skills/task/SKILL.md`, the `in_progress` → `in_review` index line: one clause, "only when every check is green, or recorded as failing; see implementing.md". Index only.
3. Add one case to `tests/Test-Plugin.ps1` asserting the gate names `checks failing:`. No budget, no counter, no round count in the protocol.
4. Bump `.claude-plugin/plugin.json` to 0.20.0. Run the suite.
5. Out of this repo: the factory's fix loop, its 2-round budget across passes, and where it counts them. That is a separate entry in `dark-factory-plugin` that depends on this gate.

## Open questions for a human

- Whether the gate should also apply with `create_pull_request` off. The entry scopes it to requests on; this plan follows that.
- Verification needs a real request with a failing check, which this repo cannot run (`create_pull_request: false`). The check will be reported as not run unless a request-enabled project is used.

Answered by the accepted plan: the counter is the driver's, and the gate applies only with requests on.

# How to review

base: up to date

1. Branch `task/only-green-checks-reach-in-review`, diff against `main`: the gate paragraph in `skills/task/references/implementing.md`, before `Either way, append a ## How to review`; one clause in the `in_progress` → `in_review` index line in `skills/task/SKILL.md`; the case `in_review is set only with every check green, or the failure recorded` in `tests/Test-Plugin.ps1`; `plugin.json` bumped to 0.20.0.
2. Run `powershell -NoProfile -File tests\Test-Plugin.ps1` on the branch: passed 89, failed 0. Run by the agent.
3. Budgets raised in the same commit as the rule: `implementing.md` 3700 → 4000, `SKILL.md` 15800 → 15900, whole protocol 25500 → 25800. Each is the size the rule adds.
4. Not run: the gate on a real request with a failing check, which needs `create_pull_request` on. This repo cannot run it.
5. The factory's fix loop, its round budget and where it is counted are not changed here; they live in `dark-factory-plugin`.
