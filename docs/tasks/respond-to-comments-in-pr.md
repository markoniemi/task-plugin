---
id: respond-to-comments-in-pr
status: done
priority: medium
kind: task
branch: task/respond-to-comments-in-pr
---

- what if there are comments in pr, how to feed them back to ai? Should ai read comments from pr and act on them?

# Implementation Plan

## What the protocol does today

A human's review of a request reaches the agent as one thing: `reviewDecision` in
`skills/task/references/pull-request.md`. `CHANGES_REQUESTED` sets `changes_requested`,
and the agent then works from `## How to review` and the task file alone. The request's
comments never reach it, so a line-level review comment is lost unless the human also
writes it into the task file by hand.

## Proposed rule

When the agent takes a task from `changes_requested`, it also reads the comments on the
open request, and treats them as part of what the review asked for. It does not reply
on the host: the protocol still writes to the host only to open a request and to read
its state.

## Steps

1. `skills/task/references/pull-request.md`: add, per host, the command that lists the
   request's comments, next to the existing `gh pr view` / `glab mr view` row. Both
   review-level bodies and inline comments are needed.
2. `skills/task/references/implementing.md`, the `changes_requested` → `in_review`
   section: before fixing, read those comments, then fix what the review and the
   comments ask for, and say in the task file which comments were acted on.
3. `skills/task/SKILL.md`: the `changes_requested` → `in_review` index line stays as it
   is; no second copy of the rule.
4. `tests/Test-Plugin.ps1`: one case asserting `implementing.md` names reading request
   comments at `changes_requested`, and `pull-request.md` names the comment command.
   Raise budgets only if the rule needs it, in the same commit.
5. Bump `.claude-plugin/plugin.json` to 0.22.0. Run the suite.

## Open questions for a human

- Act on every comment, or only on review-level requests for changes? Nits and
  questions in a review are not all requests for change. Proposal: act on all, and
  record the ones the agent declined with the reason.
- Read comments only at `changes_requested`, or also while the request sits in
  `in_review`? Proposal: only at `changes_requested`, so a reviewed branch does not
  move under the reviewer.
- Reply to comments on the host, or only change the branch? Proposal: change the branch
  only, since replying is a write to the host the protocol does not make today.
- Verification needs a real request with comments, which this repo cannot run
  (`create_pull_request: false`). It will be reported as not run unless a request-enabled
  project is used.

### Answers

1. act on all. decline as necessary
2. task state is in_review when there is pull-request
3. can you reply to comments in pr? that would be nice. if not possible, then only change branch
4. yes, well test this in another project

# How to review

base: up to date

1. Branch `task/respond-to-comments-in-pr`, diff against `main`: `skills/task/references/pull-request.md`, section **Comments on an open request** (the GitHub list and reply commands, and the rule to act or decline each and reply to all); `skills/task/references/implementing.md`, the last paragraph of `changes_requested` → `in_review`; `skills/task/SKILL.md`, a new Transitions line for `in_review` with a request open; the test case `an open request is read for comments, and every comment is answered`; `plugin.json` at 0.21.0.
2. Run `powershell -NoProfile -File tests\Test-Plugin.ps1` on the branch: passed 90, failed 0. Run by the agent.
3. Budgets raised in the same commits as the rules that earn them: `SKILL.md` 16200, `implementing.md` 4500, `pull-request.md` 4800, whole protocol 27600. The whole-protocol figure is up about 1,700 characters from this rule, the largest single growth to date.
4. Reading of answer 2: I took it as "while the request is open, the task is `in_review`, and comments are read there as well as at `changes_requested`". If you meant the comment pass should wait for `changes_requested`, say so and I will remove the `in_review` path.
5. Not run: the GitHub commands against a real request. `gh` flags were checked offline with `gh pr view --help`, `gh api --help` and `gh pr comment --help`. The endpoints themselves are not checked. Run them in the other project (answer 4).
6. GitLab comments are not read or answered: the rule says so and leaves them unread. Not run there either.