---
create_branch: false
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

file: [powerpoint-presentation.md](powerpoint-presentation.md)

- when tasks workflow and plugin/skill implementation, a powerpoint presentation would be nice

### use agents [plan_review, low]

file: [use-agents.md](use-agents.md)

- should there be a config value that states whether agents should be used or not?

### feature: put how to review in the request body [draft, low]

file: [put-how-to-review-in-the-request-body.md](put-how-to-review-in-the-request-body.md)

- Use case C in `docs/UseCases.md`: the branch carries work only, so the request's diff holds no task file and `## How to review` is not in the request. It is on `main` at a stable path, readable in a browser without a checkout, but a reviewer opens the request first and finds nothing telling them how to review it.
- Write the request body from the task file's `## How to review` when the request is opened, and refresh it when `changes_requested` → `in_review` pushes new commits. A reviewer reads the description before any diff, so the body is better placed than a file in the diff would be.
- `skills/task/references/host.md` opens with `--fill`, which fills title and body from the commits. Check first: `gh` may reject `--fill` together with `--body-file`, in which case `--fill` goes and the title comes from the task's heading. Roughly `gh pr create --title <title> --body-file <path> --base main --head <branch>`, `glab mr create --title <title> --description <text> --target-branch main --source-branch <branch>`, and `gh pr edit --body-file` for the refresh.
- The body is a copy of the section into another system, like a commit message, not a second copy of a rule. Generate it from the task file so there is one author.
- **Not** by moving the task file onto the branch, which is the obvious alternative and costs four things: a cancelled task's unmerged branch is deleted with `git branch -D`, taking the file and the description written before the branch existed; the task file stops being the source of truth for `status` and the brackets become the register instead; a task that writes no code never makes a branch, so the file's home would vary per task and not per configuration; and editing a branch file in GitHub's web editor adds a commit to the open request, so a human still could not set `approved` there after approving.

### name which transitions are status-only [draft, low]

file: [name-which-transitions-are-status-only.md](name-which-transitions-are-status-only.md)

- `commit_state_changes` on means a **status-only** change — the task file's `status` and the brackets that mirror it, and nothing else — is a commit of its own. The protocol says that, but never says which transitions are status-only, so the reader has to work it out per transition.
- Evidence it is too implicit: implementing `where task state lives` I committed `planning` → `planned` and `approved` → `done` as status-only when both carry content (the plan section, and the merge), which made that task nine commits on `main` where five would have done.
- Say it transition by transition in **Where the state lives** or beside each transition: `planned` → `in_progress` and `in_review` → `approved` are status-only; `planning` → `planned`, `in_progress` → `in_review` and `approved` → `done` always carry content, so the flip rides that commit even with the key on.
- A test should assert the protocol names them, since the cost of getting it wrong is silent commit noise rather than a failure.

### link to pr [draft, medium]

- is it possible to add a link to pr in task file when pr is done?

### respond to comments in pr [done, medium]

file: [respond-to-comments-in-pr.md](respond-to-comments-in-pr.md)

- what if there are comments in pr, how to feed them back to ai? Should ai read comments from pr and act on them?

### task: the task file is the only status, brackets mirror it [cancelled, medium]

file: [the-task-file-is-the-only-status-brackets-mirror-it.md](the-task-file-is-the-only-status-brackets-mirror-it.md)

The Backlog mirror rule says a human's bracket change is copied into the task file.
That makes the brackets a second source of truth, and it is not how humans work: the
human always sets the task file, and the brackets drift when nobody picks the task up.

- The task file is the only place a human sets `status` or `priority`.
- The brackets are a mirror. Whenever the agent touches the backlog, it rewrites the
  brackets from the file. A bracket edit is overwritten, not copied.
- Creating a task still takes `status` and `priority` from the entry's brackets, since
  the entry is the only source before a file exists. After that the file wins.
- Keep the kind rule: a changed heading prefix is still reported as a mismatch and
  stopped on, because a branch name is fixed once it exists.
- Depends on nothing here. The factory side is `bracket mirror follows the task file`
  in `dark-factory-plugin`, which implements the rewrite.
- Verification: a test that edits a bracket by hand and asserts the mirror step
  rewrites it from the file.

### config for branch [done, high]

file: [config-for-branch.md](config-for-branch.md)

- older repos may use master, not main
- some workflows use 'develop' branch to keep main clean
- some project may use epic branch where feature are merged, and epics are merged into main only by human
- how to overcome this? have a config for main branch name? 'main_branch'? would this also change factory plugin?

### push main branch [done, high]

file: [push-main-branch.md](push-main-branch.md)

- Evidence: in interface-log the factory stopped at every request. Opening one pushes the task branch, and that branch carries every unpushed `main` commit under it, so the request diff is polluted. The factory rules say a pass never pushes `main`, so it cannot reach `in_review` unattended while `main` has state commits. A human had to push `main` by hand each time.
- Options: (1) when a request is opened, the factory pushes `main` first, fast-forward only, then the branch; (2) cut task branches from `origin/<main_branch>` and cherry-pick only the code commits, so `main` never needs a push. Option 1 is simpler; option 2 keeps the human gate on `main`.
- Decide whether "pushing `main` is the human's" is a deliberate review gate. If it is, option 2. If not, option 1.
- Verification: a pass with unpushed state commits on `main` reaches `in_review` with a request whose diff contains only the task's code.

### workflow skills [plan_review, high]

file: [workflow-skills.md](workflow-skills.md)

- is there any benefit of explicitly calling documentation, implementation and review skills during workflow? Or if those skills exist, they will be called anyway? Does task plugin do any review phase?
