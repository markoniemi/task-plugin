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
   (see **Backlog mirror**), and find the transition its `status` calls for in the
   **Transitions** index. When that line names a `references/` file, read it now:
   one status is known, so one file is read. Stop at the first step that is a
   human's.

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

* `kind:` is the kind the heading's prefix names (see **Kinds**); no `kind:` key
  means `task`.
* `branch:` is there when `create_branch` permits a branch (see
  **Configuration**), and always reads `<kind>/<id>`. It **names** the branch and
  does not assert that it exists yet (see **Lazy branches**). With
  `create_branch` off the task has no branch and the key is left out.
* The task file is the source of truth for `status` and `priority`. The brackets in
  `Tasks.md` mirror it; keep them in step (see **Backlog mirror**).


## Kinds

A backlog heading may name its kind before a colon:

```markdown
### feature: add a login page [draft, high]
### bump the plugin version [draft, low]
```

The second has none, and **no prefix means `task`**.

| Kind | Branch |
| :- | :- |
| `feature` | `feature/<slug>` |
| `bug` | `bug/<slug>` |
| `task` | `task/<slug>` |

Naming the branch is all a kind decides. Whether a plan is required is the
**status** (see **Transitions**); whether a branch is permitted at all is
**Configuration**.

* Those three are the only kinds, matched case-insensitively. A word that names
  urgency is not one, because nothing here acts on urgency.
* **The prefix is stripped before the slug is derived**: the first example gives
  `add-a-login-page` and `feature/add-a-login-page`.
* Any other word before a colon is part of the title, so `### fix: parser crash`
  is a `task` titled `fix: parser crash`. Do not guess at a fourth kind, and do
  not stop to ask.
* The brackets stay `[<status>, <priority>]`. The kind never goes in them.
* **No kind skips `in_review`**, and every kind writes `## How to review` on the
  way there.

## Creating a task

When the named task has no task file yet:

1. Read the kind and the title from the heading as **Kinds** describes, then derive
   the slug from the title: lower-case it, replace every run of characters outside
   `a-z0-9` with a single `-`, then strip any leading and trailing `-`. So
   `task id/name` gives `task-id-name`.
2. Check the slug. It must match `^[a-z0-9][a-z0-9-]*[a-z0-9]$` — always a legal
   git branch name, so nothing else has to be checked — be at most 60 characters
   long, and belong to no existing task file. When the check fails, do not invent a
   different slug: stop and ask the human to edit the heading.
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
* A human who changed the heading's prefix changed the `kind:`: copy it across and
  update `branch:` with it. Once the branch exists its name is fixed, so report the
  mismatch and stop rather than renaming a branch or leaving the two out of step.

Which copy of those two files is the state, `main`'s or a branch's, is
**Where the state lives**.

## Where the state lives

A status is written in two places — the task file's frontmatter and the brackets
that mirror it — and `commit_state_changes` decides which branch holds them:

| | Where the task file and its brackets live | `main` is current |
| :- | :- | :- |
| `commit_state_changes: true` | on `main`, always | yes, at every transition |
| `commit_state_changes: false` | with the work, on the branch while it exists | no — stale from `in_progress` until the merge |

With the key on the branch carries **work only**: it never writes `Tasks.md` or a
task file, so the bookkeeping happens on `main` — switch to `main`, write the
status, commit, switch back. Two live branches therefore never collide over
`Tasks.md`. Anything else under `docs/tasks/`, its `README.md` included, is
ordinary documentation and travels with the work; `## How to review` and
`## Result` are part of the task file, so they are written on `main` too, while
the work they describe sits on the branch.

With the key off nothing writes `docs/tasks/` on `main` between `in_progress` and
the merge in `approved` → `done`, and that merge is what brings `main` up to date.

**Reading it.** `main` is the state. A session standing on the task's own branch
with the key off is already reading that branch, which needs no rule. Nothing
reads *another* branch's task file: do not go looking for one, and never treat
the more recently written of two copies as the true one.

## Configuration

Six keys decide what the transitions may do. Four are booleans;
`pull_request_url` and `main_branch` are strings.

| Key | Default | What it decides |
| :- | :- | :- |
| `create_branch` | `true` | A task may have its own branch. |
| `create_pull_request` | `false` | Reaching `in_review` opens a request on the host. |
| `squash_on_merge` | `true` | Merging a task branch squashes it into one commit. |
| `commit_state_changes` | `true` | A status change is a commit of its own. |
| `pull_request_url` | `""` | Where requests are created and tracked, when `origin` does not say. |
| `main_branch` | `main` | The branch that holds the state and receives every merge. Wherever this protocol says `main`, it means this branch. |

Precedence for each key, highest first:

1. The YAML frontmatter at the very top of `docs/tasks/Tasks.md`:

   ```markdown
   ---
   create_branch: true
   create_pull_request: false
   squash_on_merge: true
   commit_state_changes: true
   main_branch: main
   ---
   ```

2. The defaults in the table above.

That frontmatter is the only place a value is configured. The plugin holds no
settings, so a key is either written down in the project the task belongs to or
left at its default — never answered per machine, where a second agent or a fresh
clone could not read it.

An unknown key there is ignored, and a bad value is never guessed at: stop and ask
the human to fix it. Bad means anything but `true` or `false` for a boolean, anything
that is not a URL with a scheme and a host for `pull_request_url`, and for
`main_branch` a name that `git check-ref-format --branch` rejects or that names no
local branch. A
frontmatter block that is not at the very top of `Tasks.md` is not configuration.

`create_branch` and `create_pull_request` are a **ceiling, not a default**: `false`
takes the thing away from every task and nothing per task overrides it, `true` only
permits it, and which work uses it is this protocol's decision. The other three are
not ceilings:

* `squash_on_merge` shapes **the one merge this protocol performs itself**, in
  `approved` → `done` with a branch and no request. Nowhere else: with no branch
  nothing is merged, and a request is merged and squashed by the host's own
  settings.
* `main_branch` is not a permission. It only names the branch the bookkeeping and the
  merges go to, so the commands in the references use it where they say `main`.
* `pull_request_url` names the host; empty, which it is unless a project says
  otherwise, derives it from `origin` instead. Which hosts can be driven, which
  are refused and what a refusal leaves behind is
  `skills/task/references/pull-request.md`, read when a request is opened. A value
  opens nothing `create_pull_request` has not permitted, and with requests off the
  key is ignored.
* `commit_state_changes` decides whether a **status-only change** — a task file's
  `status` and the brackets that mirror it, and nothing else — is a commit of its
  own:
  * On, the default: commit it when you make it. That commit is what tells
    another agent working the same backlog that the task is taken.
  * Off: let the next commit that has content carry it, which with a branch is the
    branch's first commit, so the squash leaves one commit on `main` instead of
    two. Nothing else left to commit and the change still uncommitted: commit it
    then, on the branch when the work lives there.

  It decides **where** the bookkeeping lives too (see **Where the state lives**),
  because a second reader needs both at once: a commit it can see, in the branch
  it reads. An unattended agent therefore needs the key on, which is why it
  defaults on. Off never means rewriting history either — a status change already
  committed stays its own commit, and nothing is reset, amended or force-pushed to
  collapse it.

`create_pull_request: true` with `create_branch: false` is a contradiction: there
is no branch to open a request from. Report it and stop rather than resolving it
either way.

## Lazy branches

With `create_branch` on, the branch is not made when a task reaches
`in_progress`, but at the first moment there is **something to commit**: create
the branch named in `branch:`, switch to it, commit there. The branch starts at
`origin/<main_branch>` when the remote has that branch, and at local `<main_branch>`
only when it does not. Local `main` can hold status commits nothing has pushed, and a
branch cut from it would carry them into the request. Fetch before cutting, so
`origin/<main_branch>` is current.

What that first commit holds depends on `commit_state_changes`. With the key on
the status change is already committed on `main`, so the first commit is work and
the branch never writes `Tasks.md` or a task file. With the key off a status change
alone is not something to commit, so the first commit is the one that carries it
(see **Configuration** and **Where the state lives**).

A task that writes no code — a decision record — therefore never creates a branch
at all, and reaching `done` has nothing to merge. That is why `branch:` names a
branch and **does not assert** that it exists.

## Transitions

An index: one line per transition, who owns it and what it does. Every status in
the frontmatter enum appears below. A human's gate is whole here — the rule is
"not yours, stop". The agent's transitions keep their detail in a `references/`
file, and a line naming one means **read that file now**, when that transition is
the one you are about to run.

**`draft` → `planning` or `planned`** — human only, both routes, and the human
chooses which. Do not set either yourself. `planning` asks for a plan; `planned`
with no `# Implementation Plan` section means there is nothing worth planning:
implement it.

**`planning` → `plan_review`** — the agent's: append a `# Implementation Plan`
section to the task file — the steps, and any open question a human must answer —
set `plan_review` and stop.

**`plan_review` → `planned` or `planning`** — human only: the plan is the AI's
work, so the AI never clears it. Accepted → `planned`. Needs rewriting →
`planning`, or `draft`. Never set any of them yourself, and never implement a task
sitting at `plan_review`.

**`planned` → `in_progress`** — the agent's: sets `in_progress`, commits it where
the state lives, then writes the code, the **unit tests** and the documentation
the change makes wrong, on the task's branch when there is one; see
`${CLAUDE_PLUGIN_ROOT}/skills/task/references/implementing.md` — read that file
now.

**`in_progress` → `in_review`** — the agent's: appends `## How to review` to the
task file, opens a request when requests are on, and sets `in_review` — only with every check
green, or with the failure recorded; see
`${CLAUDE_PLUGIN_ROOT}/skills/task/references/implementing.md` — read that file
now.

**`in_review` → `approved`** — human only. A human follows `## How to review` and
reads the branch diff, the commits on `main` when there is no branch, or the open
request on the host. Nothing tracks whether they did: the status reaching
`approved` is the whole signal. Accepted → `approved`. Otherwise →
`changes_requested`. With `create_pull_request` on, that decision is recorded on
the host first, so the agent reads it there: a merged request goes to `done` and a
rejected one to `changes_requested`, and **the agent never writes `approved`**;
see `${CLAUDE_PLUGIN_ROOT}/skills/task/references/pull-request.md` — read that
file now.

**`in_review`, with a request open** — the agent's: reads the request's comments,
acts on or declines each, replies on the host, and stays `in_review`; see
`C:/Users/marko/Documents/Git/task-plugin/skills/task/references/pull-request.md` — read that
file now.

**`changes_requested` → `in_review`** — the agent's: fixes what the review asked
for where the work lives, commits, and sets `in_review` again; see
`${CLAUDE_PLUGIN_ROOT}/skills/task/references/implementing.md` — read that file
now.

**`approved` → `done`** — the agent's: merges the branch, or checks that the host
merged the request, deletes the branch and sets `done`; see
`${CLAUDE_PLUGIN_ROOT}/skills/task/references/landing.md` — read that file now.

**any → `cancelled`** — human only, from every status but `done`, and terminal:
the work will not happen, or it happened and was reverted. Never set it yourself.
A human who changes their mind sets the status back by hand; nothing transitions
out of `cancelled`. The cleanup when you next pick a cancelled task up — which
branch to delete, and what never to do to `main` — is in
`${CLAUDE_PLUGIN_ROOT}/skills/task/references/landing.md`; read that file now when
you meet one.

## Cleaning up

Deleting finished tasks is the `clean-tasks` skill, and it happens only when a human
asks for it — never as part of reaching `done`, and never as part of cancelling.

## Shell

On Windows, use the PowerShell tool rather than Bash.

* No `&&` or `||` in PowerShell 5.1: use `;`, and `if ($?) { ... }` to run a command
  only when the previous one succeeded.
* `python` may not be on `PATH`.
* Here-strings (`@'...'@`), not heredocs. The closing `'@` must start at column 0.
