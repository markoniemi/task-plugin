---
id: where-task-state-lives
status: done
priority: high
kind: task
branch: task/where-task-state-lives
---

A task's status commit goes where the work lives — the task branch — while the
backlog that is read lives on `main`. With `create_pull_request: false` nothing is
pushed either, so between `in_progress` and the merge the two never meet: `main`
still says `planned` for a task that is `in_review`, and a tool reading `main`
starts the same work twice.

Review happens on the branch, so the status in the branch is the correct one. The
protocol should say so: when `branch:` names a branch that exists, that branch's
task file and brackets are the state, and `main`'s copy is stale until the merge.

Decide what a reader does when the two disagree, and whether `main`'s mirror is
only brought up to date by the merge in `approved` → `done`.

Asked for by `dark-factory-plugin`: a pass reading `main` found two tasks at
`planned` that were already `in_review` on their branches, and the human's
`approved` was only in the branches' brackets.

# Use cases

The three deployments — one human with no factory, a factory on local git, a
factory on GitHub pull requests — are walked from their readers in
[`docs/UseCases.md`](../UseCases.md), which this task wrote. That file stays
after this task is cleaned; what follows is only what the walks settled here.

## What the cases decide

| Open question | Answer |
| :- | :- |
| 1. Is the coupling right? | Yes. Case A needs branch-held state to keep its one commit per task; B and C cannot have it. `commit_state_changes` already splits exactly those, so it stays the selector and no fifth key is added. |
| 2. Where does a human set `approved` with the key off? | On the branch — case A, step 4, where they are already standing. Not a compromise: it is the only place they look. |
| 3. Should the factory require `commit_state_changes: true`? | Yes, and the clean-tree gate means it effectively does already. This repository's own frontmatter flips to `true`. |
| 4. Do `## Result` and `## How to review` follow the task file? | Yes. On `main` in B and C, with the branch switch named as a step; on the branch in A. |

And one mechanism the cases **remove**: because the factory requires the key on,
no tool ever reads a branch's task file. Case A's stale `main` is read only by a
human standing in the session that made it. The
`git branch --list` + `git show <branch>:docs/tasks/<slug>.md` recipe the plan
below specifies is dead weight — the reader rule is "`main` is the state, unless
you are the session holding the branch".

# Implementation Plan

## What the protocol says today, and the hole in it

Nothing in `skills/task/SKILL.md` says *where* a status lives. **Backlog mirror**
says the task file is the source of truth and the brackets mirror it; **Lazy
branches** and `planned` → `in_progress` put the work, and so the commits, on the
branch. Put together, the state of a task with a live branch is only on that
branch, and `main` — the one file a reader opens, `docs/tasks/Tasks.md` — lags from
`in_progress` until the merge.

`commit_state_changes: false` widens the hole rather than causing it: with the key
on, the `in_progress` commit goes on `main` before the branch exists, so `main` is
at least one step less stale.

This session is the worked example. `clean tasks in one commit` went
`in_progress` → `in_review` → `approved` entirely inside
`task/clean-tasks-in-one-commit`; `main` said `planned` for the whole of it, and
the human's `approved` was committed on the branch (`32fab8d`) because that is
where the working tree was.

## The decision this comes down to

A status is two different things at once, and they want opposite homes:

* a **signal to another reader** — "this task is taken, do not start it" — which
  is only useful where that reader looks, which is `main`;
* a **record of the work**, which belongs with the work, on the branch, and
  arrives on `main` when the work does.

`commit_state_changes` already splits projects along exactly that line: on means
somebody else is reading, off means nobody is. The use cases confirm the split
rather than a fifth key — case A needs branch-held state to keep its one commit
per task, and cases B and C cannot have branch-held state at all — so the key
stays the selector:

| | Where the task file and brackets live | `main` is current |
| :- | :- | :- |
| `commit_state_changes: true` | on `main`, always — the branch carries **work only** and never touches `docs/tasks/` | yes, at every transition |
| `commit_state_changes: false` | with the work, on the branch while it exists | no — stale from `in_progress` until the merge, and that is accepted |

With the key on this also removes a conflict: the branch never modifies
`docs/tasks/`, so neither two live branches nor the squash merge can collide
there.

**The reader rule.** `main` is the state. The one exception is a session standing
on the task's own branch with the key off, and that needs no rule, because the
branch already *is* its working tree. No tool ever reads another branch's task
file, so the protocol specifies no `git show` recipe and no "whichever is newer".

The cost, with the key on: the agent works on the branch while the task file lives
on `main`, so each status change is a switch to `main`, the edit, the commit and a
switch back. One register is worth it.

## Steps

1. `skills/task/SKILL.md` — a new short section, **Where the state lives**, after
   **Backlog mirror** and before **Configuration**:
   * the two homes and which key picks them, as the table above;
   * the reader rule, as **The reader rule** above states it: `main` is the state;
     a session on the task's own branch with the key off is already reading that
     branch. **No** `git show` of another branch and **no** "whichever is newer".
   * with the key on: the branch never touches `docs/tasks/`, so the agent
     switches to `main` for the bookkeeping and back to the branch for the work,
     and `main` is current at every transition;
   * with the key off: `main` is brought up to date by the merge in `approved` →
     `done` and by nothing else — no mid-task mirror commit on `main`.

   Then point `docs/UseCases.md` at it by name, in that file's **What picks
   between them**, which today says only "`skills/task/SKILL.md` holds the rule".
2. `skills/task/SKILL.md` — the transitions that commit a status change say which
   home they are writing to: `planned` → `in_progress`, `in_progress` →
   `in_review`, `changes_requested` → `in_review`, and `approved` → `done`. The
   `## How to review`, `## Result` and (the factory's) `## AI review` text is part
   of the task file, so it follows the file's home — on `main` with the key on,
   which means a bookkeeping commit on `main` while the work sits on the branch.
   Say that outright; it is use-case question 4 and the answer is yes.
3. `skills/task/SKILL.md` **Backlog mirror** — one line pointing at the new
   section, since "the task file is the source of truth" now has a *which copy*
   question attached.
4. `skills/task/SKILL.md` **Configuration** — the `commit_state_changes`
   paragraph gains the second consequence (the key also decides where the
   bookkeeping lives, with a pointer to the new section) and one line saying the
   key on is what any second reader requires, which is why it defaults on.
5. `skills/task/SKILL.md` **Lazy branches** — it says today that with the key off
   the branch's first commit is the one carrying the status change. With the key
   on that is now false in the other direction too: the branch's first commit is
   work, and never the status flip. Make the wording say both.
6. `skills/next-task/SKILL.md` — it reads `Tasks.md` and copies the brackets into
   a new task file. It skips every entry with a `file:` line, so a stale branch
   copy cannot mislead it, but the backlog it reads is `main`'s either way: one
   line saying so, pointing at the new section.
7. `README.md` — the configuration table row for `commit_state_changes` and the
   paragraph under it: the second consequence, in the human's terms.
8. `docs/tasks/README.md` — the same, plus where to set `approved`: with the key
   on, on `main`, which is where you are; with it off, on the branch you reviewed.
   Check that the one-commit-versus-two passage still reads true.
9. `skills/init/templates/Tasks.md` and `skills/init/SKILL.md` — the template
   ships `commit_state_changes: true`, which is now also a choice about where the
   state lives. Extend the template's comment to say so; the template must still
   stand alone.
10. `.claude-plugin/plugin.json` — extend the `commit_state_changes` description
    with the second consequence, and bump `version` to `0.12.0`.
11. `docs/tasks/Tasks.md` frontmatter — flip `commit_state_changes` to `true`.
    This repository has an unattended reader, so it is case B; the key off would
    stop a factory pass at its clean-tree gate. Done as part of this task.
12. `tests/Test-Plugin.ps1`:
    * add `Where the state lives` to the section list in *the sections the other
      skills point at still exist*;
    * the new section names both homes and names `commit_state_changes` as what
      picks between them;
    * with the key on, the protocol says the branch never touches `docs/tasks/`;
    * the reader rule is unambiguous — assert the protocol contains **no**
      "whichever is newer" style rule and **no** `git show <branch>:docs/tasks`
      recipe;
    * **Backlog mirror** and **Configuration** both reference the new section;
    * **Lazy branches** keeps its existing guard (line 397) and still passes after
      step 5 rewords it;
    * `docs/UseCases.md` exists, names all three configurations, and names the
      new section — it is the one file that explains *why* the keys are set the
      way they are, and nothing else keeps it in step.
13. Verify: `powershell -NoProfile -File tests\Test-Plugin.ps1`.

## Out of scope

**Taking the review outcome from the host.** Use case C leaves the human's
approval in two places: the host's review state and the task file. Closing that
gap turns on whether an agent transcribing a decision the host recorded is the
same thing as an agent making it — which is a question about what `in_review` →
`approved` means, not about where state lives. Its own task, now in the backlog
as **take the review outcome from the host**.

## Result

`skills/task/SKILL.md` gained **Where the state lives**, between **Backlog
mirror** and **Configuration**: the two homes as a table, the reader rule, and
what the key on costs (a switch to `main` for the bookkeeping). Four transitions
now name the home they write to, and **Backlog mirror**, **Configuration** and
**Lazy branches** point at the new section. `commit_state_changes` is documented
as deciding two things in `README.md`, `docs/tasks/README.md`,
`skills/init/templates/Tasks.md` and `plugin.json`, whose version is `0.12.0`.
`skills/next-task/SKILL.md` says the backlog it reads is `main`'s, and why no
other copy can be more current for an entry with no `file:` line.

As planned, the reader recipe is **gone** rather than written: no
`git branch --list`, no `git show <branch>:docs/tasks/<slug>.md`. A test asserts
the protocol contains neither, and no "whichever is newer" rule.

Two departures from the plan:

* **The rule protects the two state files, not the directory.** The plan said
  the branch "never touches `docs/tasks/`". That is wrong, and this task broke it
  immediately: `docs/tasks/README.md` is documentation a task may change as work,
  and this one does. The protocol now says the branch never writes `Tasks.md` or
  a task file, and a test asserts the broader form is *not* used.
* **Step 9's `skills/init/SKILL.md` needed no change.** It only lists the four
  defaults in the report it prints; it states nothing about what they mean, so
  there was nothing to extend. The template beside it carries the explanation and
  was changed.

The protocol's own run of this is the evidence: the status commits
(`0511cf4`, and the earlier `planning` → `planned`) are on `main`, the work
(`46f16b2`) is on the branch, and
`git diff main...task/where-task-state-lives -- docs/tasks/Tasks.md docs/tasks/where-task-state-lives.md`
is empty.

## How to review

1. `git checkout task/where-task-state-lives` first — the change is there, and
   the tests are part of it. Then
   `powershell -NoProfile -File tests\Test-Plugin.ps1` → `passed 76, failed 0,
   skipped 0`. On `main` the same command gives `passed 71`, which is the count
   before this task, not a failure: the five new cases live on the branch, under
   the `where the state lives` heading.
2. Read `skills/task/SKILL.md`, **Where the state lives** — it is the whole
   change in one screen. Then check the reader rule says only that `main` is the
   state, and sends you nowhere.
3. `git diff main...task/where-task-state-lives` — eight files, 161 insertions.
   `plugin.json` is the version bump; the rest is prose and tests.
4. `git diff main...task/where-task-state-lives --name-only -- docs/tasks/Tasks.md docs/tasks/where-task-state-lives.md`
   prints nothing. That is the new rule holding on its own implementation: the
   branch carries no state change.
5. The version moved to `0.12.0`, so run `/plugin` then `/reload-plugins` before
   invoking this plugin's skills in this repository, or the cached `0.11.0`
   protocol runs against the new files.
