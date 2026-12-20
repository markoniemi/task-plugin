# Branches

The rules that apply only with `create_branch` on. **Configuration** in
`skills/task/SKILL.md` sends you here; a project with branches off never reads
this file.

## Where the state lives with a branch

`commit_state_changes` decides which branch holds the task file and its brackets:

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
A status-only change then rides the branch's first commit, so the squash leaves
one commit on `main` instead of two.

The key decides both at once because a second reader needs both: a commit it can
see, in the branch it reads. An unattended agent therefore needs the key on, which
is why it defaults on.

## Lazy branches

The branch is not made when a task reaches `in_progress`, but at the first moment
there is **something to commit**: create the branch named in `branch:`, switch to
it, commit there. The branch starts at `origin/<main_branch>` when the remote has
that branch, and at local `<main_branch>` only when it does not. Local `main` can
hold status commits nothing has pushed, and a branch cut from it would carry them
into the request. Fetch before cutting, so `origin/<main_branch>` is current.

What that first commit holds depends on `commit_state_changes`. With the key on
the status change is already committed on `main`, so the first commit is work and
the branch never writes `Tasks.md` or a task file. With the key off a status change
alone is not something to commit, so the first commit is the one that carries it
(see **Configuration** and **Where the state lives**).

A task that writes no code — a decision record — therefore never creates a branch
at all, and reaching `done` has nothing to merge. That is why `branch:` names a
branch and **does not assert** that it exists.

## The merge

`squash_on_merge` shapes **the one merge this protocol performs itself**, in
`approved` → `done` with a branch and no request. Nowhere else: a request is merged
and squashed by the host's own settings.
