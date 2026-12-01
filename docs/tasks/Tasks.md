---
create_branch: true
create_pull_request: false
squash_on_merge: true
commit_state_changes: true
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

### commit state changes [done, medium]

- task-plugin commits all state changes. This creates a lot of commits. Commiting state changes is important with multiple concurrent agents, but with single agent. Add a config value which changes this behaviour.

### state for plan review [done, medium]

file: [state-for-plan-review.md](state-for-plan-review.md)

- ai moves task from planning to planned. Running /next-task starts that task. Would it be safer if there was some state for plan review, and human change state to planned?

### use agents [planning, low]

- should there be a config value that states whether agents should be used or not?

### clean tasks in one commit [done, high]

file: [clean-tasks-in-one-commit.md](clean-tasks-in-one-commit.md)

- no need to create a commit from each task when running clean tasks.

### pending state [cancelled, high]

- factory plugin might require pending state. is it feasible? what is the state after pending? in_progress?

### where task state lives [done, high]

file: [where-task-state-lives.md](where-task-state-lives.md)

- A task's status commit goes where the work lives — the task branch — while the backlog that is read lives on `main`. With `create_pull_request: false` nothing is pushed either, so between `in_progress` and the merge the two never meet: `main` still says `planned` for a task that is `in_review`, and a tool reading `main` starts the same work twice.
- Review happens on the branch, so the status in the branch is the correct one. The protocol should say so: when `branch:` names a branch that exists, that branch's task file and brackets are the state, and `main`'s copy is stale until the merge.
- Decide what a reader does when the two disagree, and whether `main`'s mirror is only brought up to date by the merge in `approved` → `done`.
- Asked for by `dark-factory-plugin`: a pass reading `main` found two tasks at `planned` that were already `in_review` on their branches, and the human's `approved` was only in the branches' brackets.

### feature: take the review outcome from the host [draft, medium]

- Use case C in `docs/UseCases.md`, point 4: with `create_pull_request: true` the human approves the request on GitHub and then has to write `approved` into the task file on `main` by hand as well. Their decision ends up in two places and only the second one moves the pipeline, because the factory never merges a request.
- `in_review` → `approved` is a human's gate because the **decision** is theirs, not because a human has to type it. So let the agent transcribe what the host already recorded against a named reviewer with a timestamp — it copies a fact and judges nothing. Deciding stays out of reach: nothing here lets the agent approve, and the AI review still never sets `approved`.
- A merged request is the stronger signal and needs no new rule about approvals at all: nobody merges a request they rejected. So with a request, a merged request should take `in_review` straight to `done`, and `approved` becomes a state this configuration never occupies.
- That alone only automates the path that ends a task. A human who requests changes still leaves the task at `in_review` forever, and `changes_requested` → `in_review` is already the agent's transition, so that is the path with work waiting behind it. Read `reviewDecision` in the same call and both paths are covered: `gh pr view <branch> --json state,mergedAt,reviewDecision`. `glab mr view <branch> --output json` already returns the whole object.
- No new dependency: `approved` → `done` already makes that exact `gh pr view` call (`skills/task/references/host.md`), and requests cannot be opened without `gh` or `glab` in the first place. There is no host-free alternative — squash merge is the default, so the branch's commits are never ancestors of `main` and `git merge-base --is-ancestor` reports "not merged" for every squashed request.
- A request closed without merging is still `cancelled`, human only. Leave it alone.

### feature: put how to review in the request body [draft, low]

- Use case C in `docs/UseCases.md`: the branch carries work only, so the request's diff holds no task file and `## How to review` is not in the request. It is on `main` at a stable path, readable in a browser without a checkout, but a reviewer opens the request first and finds nothing telling them how to review it.
- Write the request body from the task file's `## How to review` when the request is opened, and refresh it when `changes_requested` → `in_review` pushes new commits. A reviewer reads the description before any diff, so the body is better placed than a file in the diff would be.
- `skills/task/references/host.md` opens with `--fill`, which fills title and body from the commits. Check first: `gh` may reject `--fill` together with `--body-file`, in which case `--fill` goes and the title comes from the task's heading. Roughly `gh pr create --title <title> --body-file <path> --base main --head <branch>`, `glab mr create --title <title> --description <text> --target-branch main --source-branch <branch>`, and `gh pr edit --body-file` for the refresh.
- The body is a copy of the section into another system, like a commit message, not a second copy of a rule. Generate it from the task file so there is one author.
- **Not** by moving the task file onto the branch, which is the obvious alternative and costs four things: a cancelled task's unmerged branch is deleted with `git branch -D`, taking the file and the description written before the branch existed; the task file stops being the source of truth for `status` and the brackets become the register instead; a task that writes no code never makes a branch, so the file's home would vary per task and not per configuration; and editing a branch file in GitHub's web editor adds a commit to the open request, so a human still could not set `approved` there after approving.

### name which transitions are status-only [draft, low]

- `commit_state_changes` on means a **status-only** change — the task file's `status` and the brackets that mirror it, and nothing else — is a commit of its own. The protocol says that, but never says which transitions are status-only, so the reader has to work it out per transition.
- Evidence it is too implicit: implementing `where task state lives` I committed `planning` → `planned` and `approved` → `done` as status-only when both carry content (the plan section, and the merge), which made that task nine commits on `main` where five would have done.
- Say it transition by transition in **Where the state lives** or beside each transition: `planned` → `in_progress` and `in_review` → `approved` are status-only; `planning` → `planned`, `in_progress` → `in_review` and `approved` → `done` always carry content, so the flip rides that commit even with the key on.
- A test should assert the protocol names them, since the cost of getting it wrong is silent commit noise rather than a failure.

### status skill [cancelled, high]

file: [status-skill.md](status-skill.md)

- add status skill, which prints status of current tasks

### task: remove the plugin config layer [done, medium]

file: [remove-the-plugin-config-layer.md](remove-the-plugin-config-layer.md)

- The four configuration keys have two homes: `docs/tasks/Tasks.md` frontmatter and the plugin's `userConfig` in `.claude-plugin/plugin.json`, which the protocol reads as precedence level 2. Remove the second, so `Tasks.md` is the only place a configuration value lives.
- The keys describe the repository, not the person: they decide how work lands in that git history, so every human and every agent on the backlog must read the same values. A `userConfig` value is per-machine and uncommitted, so the same clone behaves differently elsewhere.
- It is also half-broken. The protocol text handed to `/task:task` in this repository rendered `create_branch` as `false` against its own declared default of `true`, and delivered `squash_on_merge` and `commit_state_changes` as the literal strings `${user_config.squash_on_merge}` and `${user_config.commit_state_changes}`. Only the `Tasks.md` frontmatter winning kept the runs correct.

### pull request url [done, high]

file: [pull-request-url.md](pull-request-url.md)

- from dark-factory-plugin, pull request url belongs to task plugin.
