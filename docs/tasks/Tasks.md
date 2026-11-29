---
create_branch: true
create_pull_request: false
squash_on_merge: true
commit_state_changes: false
---

# Task Backlog

Inbox for new tasks. A human adds an entry; the AI turns it into a task file. See
`README.md` for how. The rules come from the `task` plugin, not from this
directory.

Entry format — `### [<kind>: ]<short title> [<status>, <priority>]` plus a short
explanation. Once the AI has created the task file, it adds a `file: <link>` line
under the heading and keeps the brackets up to date as the status changes. An entry
is removed when its task is cleaned, so this file shows open work only.

Kinds are `feature:`, `bug:` and `task:`, written before the title, and they decide
what the branch is called and nothing else. No prefix means `task`.

The statuses, and what each transition does, belong to the plugin:
`skills/task/SKILL.md` states them and `README.md` beside this file explains them.
Priorities are `high` | `medium` | `low`.

---

## Backlog


### powerpoint presentation [draft, low]

- when tasks workflow and plugin/skill implementation, a powerpoint presentation would be nice

### reduce skill files [planning, low]

- skill files are long, is there something that can be removed?
- use ponytail to reduce?

### commit state changes [draft, medium]

- task-plugin commits all state changes. This creates a lot of commits. Commiting state changes is important with multiple concurrent agents, but with single agent. Add a config value which changes this behaviour.

### state for plan review [planned, medium]

file: [state-for-plan-review.md](state-for-plan-review.md)

- ai moves task from planning to planned. Running /next-task starts that task. Would it be safer if there was some state for plan review, and human change state to planned?

### use agents [planning, low]

- should there be a config value that states whether agents should be used or not?

### clean tasks in one commit [done, high]

file: [clean-tasks-in-one-commit.md](clean-tasks-in-one-commit.md)

- no need to create a commit from each task when running clean tasks.

