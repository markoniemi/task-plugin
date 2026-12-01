---
name: task
description: Use when asked to start, continue or finish a named task from the backlog, or when you need the task protocol itself - the status names, the task file shape, the backlog mirror and the transitions. Invoked as /task:task [name-of-task]. The task name is whatever the backlog entry's heading says.
argument-hint: "[name-of-task]"
---

# Task Protocol

The rules for processing tasks in a project's task directory, normally
`docs/tasks/`. This file is the single source of truth for the rules. A project's
own `README.md` explains them to humans; it does not restate them.

ARGUMENTS: `$ARGUMENTS` is the name of the task to work on — the heading of a
`Tasks.md` entry, or the name of a task file. With no arguments, state the protocol
and list the tasks with their statuses, and ask which one to take.

## Starting from the task name

1. Find the task. Match `$ARGUMENTS` against the headings in `Tasks.md` — both
   whole and with the kind prefix stripped (see **Kinds**) — and against the task
   file names, case-insensitively; a partial match is enough when it is
   unambiguous. Two candidates → ask which one.
2. No task file yet → create it as **Creating a task** below describes, then
   continue.
3. A task file exists → read its frontmatter, reconcile it with the entry's brackets
   (see **Backlog mirror**), and run the transition its `status` calls for in
   **Transitions**. Stop at the first step that is a human's.

## Task files

* A task is a file `docs/tasks/<slug>.md`, where `<slug>` is the slug of its
  backlog heading, derived as **Creating a task** below describes. The task files
  are every `*.md` in `docs/tasks/` except `README.md` and `Tasks.md`.
* Every task file starts with this frontmatter:

```yaml
---
id: short-description
status: draft | planning | plan_review | planned | in_progress | in_review | changes_requested | approved | done | cancelled
priority: high | medium | low
kind: feature | bug | task
branch: task/short-description
---
```

* `kind:` is the kind the heading's prefix names (see **Kinds**). No `kind:` key
  means `task`, so a task file written before kinds existed still reads correctly.
* `branch:` is there when `create_branch` permits a branch (see
  **Configuration**), and it always reads `<kind>/<id>`. The key **names** the
  branch; it does not assert that the branch exists yet (see **Lazy branches**).
  With `create_branch` off the task has no branch and the key is left out.
* The task file is the source of truth for `status` and `priority`. The brackets in
  `Tasks.md` mirror it; keep them in step (see **Backlog mirror**).


## Kinds

A backlog heading may say what kind of work it is, before a colon:

```markdown
### feature: add a login page [draft, high]
### bug: duplicate invoice rows [draft, high]
### task: bump the plugin version [draft, low]
### bump the plugin version [draft, low]
```

The last two mean the same thing: **no prefix means `task`**.

| Kind | Branch |
| :- | :- |
| `feature` | `feature/<slug>` |
| `bug` | `bug/<slug>` |
| `task` | `task/<slug>` |

Naming the branch is all a kind decides. Whether a plan is required is the
**status** (see **Transitions**); whether a branch is permitted at all is
**Configuration**.

* The prefix is matched case-insensitively, and `feature`, `bug` and `task` are
  the only three kinds. `hotfix` is not one: it names urgency, and nothing in this
  protocol acts on urgency.
* **The prefix is stripped before the slug is derived**, so the first example gives
  the slug `add-a-login-page` and the branch `feature/add-a-login-page`, not
  `feature/feature-add-a-login-page`.
* A word before a colon that is not one of the three is part of the title:
  `### fix: parser crash` is a `task` titled `fix: parser crash`. A colon in a
  title is ordinary English — do not guess at a fourth kind, and do not stop to
  ask.
* The brackets stay `[<status>, <priority>]`. The kind never goes in them.
* Every kind is reviewed by a human. **No kind skips `in_review`**, and every kind
  writes `## How to review` on the way there.

## Creating a task

When the named task has no task file yet:

1. Read the kind and the title from the heading as **Kinds** describes, then derive
   the slug from the title: lower-case it, replace every run of characters outside
   `a-z0-9` with a single `-`, then strip any leading and trailing `-`. So
   `task id/name` gives `task-id-name`.
2. Check the slug. It must match `^[a-z0-9][a-z0-9-]*[a-z0-9]$`, be at most 60
   characters long, and belong to no existing task file. A slug that matches that
   pattern is always a legal git branch name, so nothing else has to be checked.
   When the check fails, do not invent a different slug: stop and ask the human to
   edit the heading.
3. Write `docs/tasks/<slug>.md` with `id: <slug>` and `kind: <kind>`, and
   `branch: <kind>/<slug>` when `create_branch` is on (see **Configuration**);
   leave `branch:` out when it is off. Take `status` and `priority` from the
   entry's brackets.
4. Copy the entry's explanation into the body as the task description. Do not write
   an implementation plan yet.
5. Add a link to the task file as the first line under the entry's heading:
   `file: [<slug>.md](<slug>.md)`. Leave the heading and its brackets as they are.

For *the next task* rather than a named one, use the `next-task` skill.

## Backlog mirror

The brackets in a `Tasks.md` entry always read `[<status>, <priority>]`, for the
whole life of the task. Keep the mirror in step, in both directions:

* You change a task file's `status` → update that entry's brackets in the same
  commit.
* A human changed the brackets → copy the new `status` and `priority` into the task
  file's frontmatter when you next pick the task up, and work from that.
* The heading's prefix and the task file's `kind:` say the same thing. A human who
  changed the prefix changed the kind: copy it across, and update `branch:` with
  it. Once the branch exists its name is fixed, so report the mismatch and stop
  rather than renaming a branch or leaving the two out of step.

Which copy of those two files is the state, `main`'s or a branch's, is
**Where the state lives**.

## Where the state lives

A status is written in two places — the task file's frontmatter and the brackets
that mirror it — and `commit_state_changes` decides which branch holds them:

| | Where the task file and its brackets live | `main` is current |
| :- | :- | :- |
| `commit_state_changes: true` | on `main`, always | yes, at every transition |
| `commit_state_changes: false` | with the work, on the branch while it exists | no — stale from `in_progress` until the merge |

With the key on the branch carries **work only**: it never writes `Tasks.md` or
a task file, so the bookkeeping happens on `main` — switch to `main`, write the
status, commit, and switch back to the branch. Two live branches therefore never
collide over `Tasks.md`, and the merge has nothing to resolve there. Anything
else under `docs/tasks/`, its `README.md` included, is ordinary documentation and
travels with the work. `## How to review` and `## Result` are part of the task
file, so they are written on `main` too, while the work they describe sits on the
branch.

With the key off nothing writes `docs/tasks/` on `main` between `in_progress`
and the merge in `approved` → `done`, and that merge is what brings `main` up to
date. There is no mid-task mirror commit on `main`.

**Reading it.** `main` is the state. A session standing on the task's own branch
with the key off is already reading that branch, which needs no rule. Nothing
reads *another* branch's task file: do not go looking for one, and never treat
the more recently written of two copies as the true one.

## Configuration

Five keys decide what the transitions may do. Four are booleans;
`pull_request_url` is a string.

| Key | Default | What it decides |
| :- | :- | :- |
| `create_branch` | `true` | A task may have its own branch. |
| `create_pull_request` | `false` | Reaching `in_review` opens a request on the host. |
| `squash_on_merge` | `true` | Merging a task branch squashes it into one commit. |
| `commit_state_changes` | `true` | A status change is a commit of its own. |
| `pull_request_url` | `""` | Where requests are created and tracked, when `origin` does not say. |

Precedence for each key, highest first:

1. The YAML frontmatter at the very top of `docs/tasks/Tasks.md`:

   ```markdown
   ---
   create_branch: true
   create_pull_request: false
   squash_on_merge: true
   commit_state_changes: true
   ---
   ```

2. The defaults in the table above.

That frontmatter is the only place a value is configured. The plugin itself asks
for nothing and holds no settings, so a key is either written down in the project
that the task belongs to or left at its default — never answered per machine,
where a second agent or a fresh clone could not read it.

An unknown key in that frontmatter is ignored, and a bad value is never guessed at:
stop and ask the human to fix it. For the four booleans a bad value is anything but
`true` or `false`; for `pull_request_url` it is anything that is not a URL with a
scheme and a host. A frontmatter block that is not at the very top of `Tasks.md` is
not configuration.

The first two keys are a **ceiling, not a default**: `false` takes the thing away
from every task and nothing per task overrides it, and `true` only permits it —
which work uses one is this protocol's decision.

`squash_on_merge` is not a ceiling. It shapes **the one merge this protocol
performs itself**, in `approved` → `done` with a branch and no request, and it
decides nothing anywhere else: with no branch nothing is merged, and with a
request the host merges and squashes by its own settings.

`commit_state_changes` is not a ceiling either. It decides whether a **status-only
change** — a task file's `status` and the brackets that mirror it, and nothing
else — is a commit of its own:

* On, the default: commit it when you make it. That commit is what tells another
  agent working the same backlog that the task is taken.
* Off: do not commit it by itself. Leave it and let the next commit that has
  content carry it, which with a branch is the branch's first commit, so the
  squash leaves one commit on `main` instead of two. When nothing else is left to
  commit and the change is still uncommitted, commit it then — on the branch when
  the work lives there, where the merge collapses it anyway.

The key decides a second thing along with that: **where** the bookkeeping lives
(see **Where the state lives**). The two belong together because a second reader
needs both at once — a commit it can see, in the branch it reads. An unattended
agent working the same backlog therefore needs the key on, which is why it
defaults on.

Off never means rewriting history: a status change already committed stays its own
commit, and nothing is reset, amended or force-pushed to collapse it.

`pull_request_url` is not a ceiling and not a default either. Empty — which it is
unless a project says otherwise — means the host is derived from `origin`, which is
what `skills/task/references/host.md` does today. A value **replaces that
derivation**: that URL is the host, and the tool comes from it. It is not a second
way to create a request, and it never opens one that `create_pull_request` has not
permitted; with requests off it is ignored.

Only `github.com` and `gitlab.com` can be driven. A `pull_request_url` on any other
host — a self-hosted GitHub or GitLab, a Bitbucket repository — is **refused by
name** rather than attempted (see `skills/task/references/host.md`).

`create_pull_request: true` together with `create_branch: false` is a
contradiction: there is no branch to open a request from. Report it and stop
rather than resolving it either way.

## Lazy branches

With `create_branch` on, the branch is not made when a task reaches
`in_progress`. It is made at the first moment there is **something to commit**:
create the branch named in `branch:`, switch to it, and commit there.

What that first commit holds depends on `commit_state_changes`. With the key on
the status change is already committed on `main`, so the branch's first commit is
work and the branch never writes `Tasks.md` or a task file. With the key off a status
change alone is not something to commit, so the branch's first commit is the one
that carries it (see **Configuration** and **Where the state lives**).

A task that turns out to write no code — a decision record — therefore never
creates a branch at all, and reaching `done` has nothing to merge. That is why
`branch:` names a branch and **does not assert** that the branch exists.

## Transitions

**`draft` → `planning` or `planned`** — human only, both routes, and the human
chooses which. Do not set either yourself.

* `planning` asks for a plan.
* `planned` with no `# Implementation Plan` section means there is nothing worth
  planning: implement it.

**`planning` → `plan_review`** — append a `# Implementation Plan` section to the
task file: the steps, and any open question a human must answer. Set
`plan_review` and stop.

**`plan_review` → `planned` or `planning`** — human only, and the mirror of
`in_review` → `approved`: the plan is the AI's work, so the AI never clears it.
Accepted → `planned`. Needs rewriting → `planning`, or `draft`. Never set any of
them yourself, and never implement a task sitting at `plan_review`.

**`planned` → `in_progress`** — set `in_progress`, and commit it on `main` when
`commit_state_changes` is on; with that key off the change waits for the first
commit that has content (see **Configuration** and **Where the state lives**).
`planned` is only ever set by a human: from `plan_review` once they accepted the
plan, or straight from `draft` with no `# Implementation Plan` section, which
waives planning. Either
way it means cleared to implement, so implement it — never go back and write a
plan for a task a human set to `planned` without one.

Write the code, the **unit tests** and the documentation the change makes wrong.
With `create_branch` on, that work goes on the task's branch, made when there is
something to commit (see **Lazy branches**). With `create_branch` off, leave
`branch:` out of the task file's frontmatter and commit everything on `main`. No
later step audits the documentation.

A human who rejects a plan does it at `plan_review`, by setting `planning` again
or `draft` — never `planned` with the plan section deleted, which this transition
reads as a waiver.

**`in_progress` → `in_review`** — the implementation is committed and ready to be
read. With `create_pull_request` off, nothing is pushed and nothing is opened: set
`in_review`, and the human reads the branch, or the commits on `main` when there
is no branch. With `create_pull_request` on, push the branch, open the request as
`${CLAUDE_PLUGIN_ROOT}/skills/task/references/host.md` describes — read that file
now — add its URL to the task file as a `pr:` line under the frontmatter, and set
`in_review`. That file resolves the host from `pull_request_url` or from `origin`,
and refuses a host it cannot drive: when it does, the work stays committed and the
task **stays at `in_progress`**, with the host named for the human to open the
request there by hand.

Either way, append a `## How to review` section to the task file first — on
`main` with `commit_state_changes` on, so write it there and leave the branch
alone (see **Where the state lives**). A handful
of steps in whichever of these shapes fits the change: how to reach the screen and
what to look at, the exact command and the output to expect, or what to read in
what order and the command that proves it. Write steps you have run; a step you
have not run, a click-through you could not perform, says so. Do not restate the
plan or the `## Result`.

**`in_review` → `approved`** — human only. A human follows `## How to review` and
reads the branch diff, the commits on `main` when there is no branch, or the open
request on the host. Nothing tracks whether they did: the status reaching
`approved` is the whole signal. Accepted → `approved`. Otherwise →
`changes_requested`.

**`changes_requested` → `in_review`** — fix what the review asked for where the work
lives, the task branch or `main`, and commit. Then set `in_review` where the state
lives, which with `commit_state_changes` on is `main`
(see **Where the state lives**). An open request picks the new commits up when
the branch is pushed.

**`approved` → `done`** — how the work lands depends on what was permitted. With
`commit_state_changes` off, this merge is also what brings `main`'s copy of the
task file and its brackets up to date (see **Where the state lives**):

* No branch, or a branch `branch:` names that was never made: there is nothing to
  merge, so `squash_on_merge` decides nothing. Set `done` and mirror it.
* A branch and no request: merge it into `main`, delete the branch, set `done`.
  How you merge is `squash_on_merge`:
  * On — the default — squash the branch into one commit:

    ```
    git merge --squash <branch>
    git commit -m "<message>"
    git branch -D <branch>
    ```

    The delete is `-D` here because git does not record a squashed branch as
    merged and `-d` refuses it. Nothing else justifies `-D`.
  * Off: merge it fast-forward and delete the branch with `git branch -d`.
* A request: the host merges it, not you, and the host squashes and deletes the
  branch by its own settings, so `squash_on_merge` decides nothing here either.
  Check that it is merged as
  `${CLAUDE_PLUGIN_ROOT}/skills/task/references/host.md` describes — read that
  file now. Merged: delete the local branch and set `done`. Not merged yet: say so
  and stop, because merging it is the human's.

**any → `cancelled`** — human only, from every status but `done`, and terminal:
the work will not happen, or it happened and was reverted. Never set it yourself,
whatever the task turns out to cost. A human who changes their mind sets the
status back by hand; nothing transitions out of `cancelled`.

What you do when you next pick a `cancelled` task up:

* A branch the task made, never merged: delete it with `git branch -D <branch>`.
  Its commits stay reachable through the reflog until the repository's `gc`
  collects them, which is the only undo this needs.
* Commits already on `main` — the task was reverted, or the project has no
  branches: **name them and stop.** Never revert, reset or force-push to undo a
  cancelled task. Reverting published work is the human's call, and they ask for
  `git revert` by name.
* Nothing committed: nothing to do.

A cancelled task established nothing, so no documentation follows it.

## Cleaning up

Deleting finished tasks is the `clean-tasks` skill, and it happens only when a human
asks for it — never as part of reaching `done`, and never as part of cancelling.

## Shell

On Windows, use the PowerShell tool rather than Bash.

* No `&&` or `||` in PowerShell 5.1: use `;`, and `if ($?) { ... }` to run a command
  only when the previous one succeeded.
* `python` may not be on `PATH`.
* Here-strings (`@'...'@`), not heredocs. The closing `'@` must start at column 0.
