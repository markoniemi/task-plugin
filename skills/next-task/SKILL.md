---
name: next-task
description: Use when asked to take, start or plan the next task from the backlog rather than a named one - "next task", "take the next one", "what should I work on". Picks the highest-priority open entry in docs/tasks/Tasks.md, creates its task file, and runs it through the task protocol.
---

# Next task

Read the protocol first: `${CLAUDE_PLUGIN_ROOT}/skills/task/SKILL.md`. It holds the
task file shape, the statuses, the backlog mirror and the transitions. This skill
only decides **which** task is next.

## Which task is next

1. Read `docs/tasks/Tasks.md` — `main`'s copy, which is the register of what is
   taken (**Where the state lives** in the protocol). An entry with no `file:`
   line has no branch anywhere, so no other copy can be more current.
2. Skip every entry that already has a `file:` line — that task exists as a file
   already, and belongs to the `task` skill, not to this one.
3. Among the rest, take `high` before `medium` before `low`. Among equal
   priorities, the entry that appears first in `Tasks.md`.
4. Nothing left → say so, and list the entries that already have task files with
   their statuses, so the human can pick one up instead.

## Then

1. Create the task file as **Creating a task** in the protocol describes: the kind
   from the heading's prefix, the slug of the heading **with that prefix stripped**
   as both the file name and the `id`, `branch: <kind>/<slug>`, `status` and
   `priority` from the entry's brackets, the entry's explanation as the body, and a
   `file:` link added under the entry's heading. A heading that makes no usable
   slug is the human's to fix, so stop and ask.
2. Whether that task gets a branch, and whether reaching `in_review` opens a
   request, is the protocol's **Configuration**, not this skill's business. So is
   whether a plan is required: that is the entry's status, not its kind.
3. Run the transition the entry's status calls for, reading the `references/` file
   its line in the protocol's **Transitions** index names, and stop at the first
   step that is a human's — `draft` stays `draft` until a human asks for planning
   or sets `planned` to waive it, and a plan you wrote waits at `plan_review` for
   a human to accept it.
4. Report what you created, what you did, and what the human has to do next.
