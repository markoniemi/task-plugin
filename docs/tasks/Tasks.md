---
create_branch: true
create_pull_request: false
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

### not-done status [done, high]

file: [not-done-status.md](not-done-status.md)

Need a status stating that task is not implemented or the implementation reverted. What is the corresponding state in jira? Status means that task file can deleted, branch and commits removed and no need to update docs when task is deleted.
 
### audit context [done, high]

file: [audit-context.md](audit-context.md)

1. run audit context and write results to a file,
2. create a plan to fix findings,
3. review plan
4. fix findings

### reduce skill files [planning, low]

- skill files are long, is there something that can be removed?

### commit state changes [draft, medium]

- task-plugin commits all state changes. This creates a lot of commits. Commiting state changes is important with multiple concurrent agents, but with single agent. Add a config value which changes this behaviour.

### state for plan review [planned, medium]

file: [state-for-plan-review.md](state-for-plan-review.md)

- ai moves task from planning to planned. Running /next-task starts that task. Would it be safer if there was some state for plan review, and human change state to planned?

### squash before push [done, medium]

file: [squash-before-push.md](squash-before-push.md)

currently task plugin creates one commit for task state change and then creates branch. After completing the task, branch is squashed and merged to main. however this creates two commits. is it possible to config that when pull request is false and branch is merged locally, also to state change commit is squashed? does this require a new config item?

### publish dir [cancelled, high]

file: [publish-dir.md](publish-dir.md)

repo contains files that should not be publish with plugin. move plugin files to plugins dir and publish it.

### use agents [planning, low]

- should there be a config value that states whether agents should be used or not?
