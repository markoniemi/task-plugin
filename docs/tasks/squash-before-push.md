---
id: squash-before-push
status: done
priority: medium
kind: task
branch: task/squash-before-push
---

Currently the task plugin creates one commit for the task state change and then
creates the branch. After completing the task, the branch is squashed and merged
to `main`. However this creates two commits. Is it possible to configure that
when pull request is false and the branch is merged locally, the state change
commit is squashed too? Does this require a new config item?

# Implementation Plan

## What produces the extra commits today

For a task with a branch and no pull request, `main` ends up with:

1. `<task>: planned, with the implementation plan` — `planning` → `planned`.
2. `<task>: in_progress` — `planned` → `in_progress` says "set `in_progress` and
   commit it on `main`" (`skills/task/SKILL.md:199`), before the branch exists.
3. the squash commit of the branch, which also carries the `done` mirror.

So one task is two or three commits, and only the last one has any content. The
`in_progress` commit is the one the entry names, and the `planned` commit is the
same shape of noise.

## Why it cannot be fixed at merge time

Folding commit 2 into commit 3 *at the merge* means dropping a commit that is
already on `main` — `git reset --soft` over it, then recommitting. That rewrites
`main`, which breaks as soon as `main` has been pushed, and this protocol never
rewrites published history. So the fix has to be **earlier**: the state-only
change must not become its own commit in the first place. It rides on the next
commit that has content, which with a branch is the branch's first commit — and
the squash then leaves exactly one commit on `main`.

**Lazy branches** (`skills/task/SKILL.md:176`) already has the shape for this:
the branch is made at the first moment there is something to commit. The change
is that a status flip alone stops counting as something to commit.

## Does it need a new config item?

Strictly, no — the fold could just become the rule. But committing `in_progress`
on `main` immediately is what tells a *second* agent that the task is taken, which
is exactly the point the `commit state changes` backlog entry makes. So the plan
adds one key and keeps today's behaviour as its default:

| Key | Default | What it decides |
| :- | :- | :- |
| `commit_state_changes` | `true` | A status change is committed on its own. Off: it rides on the next commit that has content. |

* `true` — today: every status change is its own commit on `main`.
* `false` — a status-only change is not committed by itself. It is staged and
  waits: the branch's first content commit carries it, or, for a task that writes
  no code, the commit that lands the task's result. A task with a branch and no
  request therefore becomes one commit on `main`.

The key is not a ceiling (like `squash_on_merge`, it shapes commits rather than
permitting a thing), and it is orthogonal to `squash_on_merge` and
`create_pull_request`: with a request, the folded state change simply shows up in
the request; with `create_branch` off, everything is on `main` and the flip waits
for the next content commit there.

**This is the same key the `commit state changes` entry asks for.** Doing it once
here is the cheap route; see the open questions.

## Steps

1. `skills/task/SKILL.md`:
   * **Configuration** — fourth row in the table, fourth line in the frontmatter
     example and in the precedence list (`${user_config.commit_state_changes}`),
     and a paragraph beside the `squash_on_merge` one saying what it shapes and
     that it is not a ceiling.
   * **Lazy branches** — a status change alone is not "something to commit" when
     the key is off.
   * `planned` → `in_progress` (line 199) — the commit on `main` is conditional
     on the key.
   * `planning` → `planned`, `in_progress` → `in_review`,
     `changes_requested` → `in_review`, `approved` → `done` — each says where its
     status change is committed, so each needs the "or waits for the next content
     commit" case. State plainly that nothing is ever reset or force-pushed to
     collapse a commit already on `main`.
2. `.claude-plugin/plugin.json` — a `commit_state_changes` boolean in
   `userConfig`, default `true`, and bump `version` to `0.10.0`.
3. `docs/tasks/Tasks.md`, `skills/init/templates/Tasks.md` — the key in the
   frontmatter, `true`, with the one-line explanation the template gives the other
   three.
4. `skills/init/SKILL.md:29` — the reported configuration names four keys.
5. `README.md` (table at line 86, the frontmatter block at 95, the paragraph at
   104) and `docs/tasks/README.md` (77, 85, 92, and **What lands on `main`** at
   135) — the fourth key, and in `docs/tasks/README.md` the worked example of what
   a task leaves on `main` with it off: one commit.
6. `tests/Test-Plugin.ps1`:
   * `Get-TaskConfig` defaults (line 190) gain `commit_state_changes = $true`, and
     the precedence cases (515–530) gain one for it read from the frontmatter.
   * `the manifest declares all three configuration options` (351) becomes four,
     as does `this project states its own configuration` (546) and the template
     defaults (567–572, 622).
   * the configuration-rules case (378) lists the new key.
   * new cases: `SKILL.md` states both sides of the key; `SKILL.md` forbids
     rewriting a commit already on `main` to collapse it.
7. Verify: `powershell -NoProfile -File tests\Test-Plugin.ps1`.

Dogfooding the key in this repository is step 3 only as a written default; whether
this repository runs with it `false` is the human's call, and flipping it is a
one-line edit afterwards.

## Answered questions

1. **Fold in the `commit state changes` entry?** Yes. This task implements the key
   both entries ask for. That entry is not implemented separately; retiring it is
   the human's, because leaving the pipeline is a human-only move.
2. **Name?** `commit_state_changes`.
3. **Default?** `true` — today's behaviour stays the behaviour, and the single
   commit history is opt-in.

## Result

`commit_state_changes` exists, a fourth boolean with the same precedence as the
other three, default `true`. Off, a status-only change — a task file's `status`
and the brackets that mirror it, nothing else — is not committed by itself: it
waits for the next commit that has content, so a task with a branch leaves one
commit on `main` instead of two. The protocol says in as many words that nothing
is reset, amended or force-pushed to collapse a commit already made, which is why
the fold is earlier than the merge rather than at it.

The `commit state changes` backlog entry asked for this key too and is covered by
this change. Retiring that entry is a human-only move, so its brackets are
untouched.

The implementation is one commit on `task/squash-before-push`: `skills/task/SKILL.md`
(the key, both readings, **Lazy branches**, the `planned` → `in_progress` line),
`.claude-plugin/plugin.json` (`userConfig`, `version` `0.10.0`),
`skills/init/templates/Tasks.md` and `skills/init/SKILL.md`, `README.md`,
`docs/tasks/README.md`, this project's own `docs/tasks/Tasks.md` frontmatter, and
`tests/Test-Plugin.ps1`.

## How to review

1. Run the suite: `powershell -NoProfile -File tests\Test-Plugin.ps1` → `passed
   70, failed 0, skipped 0`. It was 68 before; the two new cases are
   `the protocol states both sides of commit_state_changes` and
   `commit_state_changes off never rewrites what is already committed`, visible
   with `-Detailed`.
2. Read `skills/task/SKILL.md` **Configuration**: the fourth table row, the
   fourth frontmatter line, the fourth `${user_config.}` value, and the paragraph
   after the `squash_on_merge` one. That paragraph is the whole rule — check that
   both readings are there and that the no-rewrite sentence is unambiguous.
3. Read the two places the rule reaches: **Lazy branches** (a status change alone
   is not something to commit) and `planned` → `in_progress` (the commit on `main`
   is now conditional). No other transition mentions the key, by design: they
   commit work, not status alone.
4. `git show --stat task/squash-before-push` for the rest — the manifest, the
   template, the two READMEs, this project's frontmatter.
5. Not run: the key's `false` path end to end. This task itself ran with the
   default `true`, so the two commits on `main` — `in_progress`, then this
   branch's squash — are exactly what the key switched off would have collapsed.
   Flipping `commit_state_changes: false` in `docs/tasks/Tasks.md` and taking the
   next task is what proves it.
