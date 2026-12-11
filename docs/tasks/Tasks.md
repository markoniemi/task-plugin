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

file: [powerpoint-presentation.md](powerpoint-presentation.md)

- when tasks workflow and plugin/skill implementation, a powerpoint presentation would be nice

### reduce skill files [done, low]

file: [reduce-skill-files.md](reduce-skill-files.md)

- skill files are long, is there something that can be removed?
- use ponytail to reduce?
- use caveman rules to simplify language

### use agents [plan_review, low]

file: [use-agents.md](use-agents.md)

- should there be a config value that states whether agents should be used or not?

### feature: take the review outcome from the host [done, medium]

file: [take-the-review-outcome-from-the-host.md](take-the-review-outcome-from-the-host.md)

- Use case C in `docs/UseCases.md`, point 4: with `create_pull_request: true` the human approves the request on GitHub and then has to write `approved` into the task file on `main` by hand as well. Their decision ends up in two places and only the second one moves the pipeline, because the factory never merges a request.
- `in_review` → `approved` is a human's gate because the **decision** is theirs, not because a human has to type it. So let the agent transcribe what the host already recorded against a named reviewer with a timestamp — it copies a fact and judges nothing. Deciding stays out of reach: nothing here lets the agent approve, and the AI review still never sets `approved`.
- A merged request is the stronger signal and needs no new rule about approvals at all: nobody merges a request they rejected. So with a request, a merged request should take `in_review` straight to `done`, and `approved` becomes a state this configuration never occupies.
- That alone only automates the path that ends a task. A human who requests changes still leaves the task at `in_review` forever, and `changes_requested` → `in_review` is already the agent's transition, so that is the path with work waiting behind it. Read `reviewDecision` in the same call and both paths are covered: `gh pr view <branch> --json state,mergedAt,reviewDecision`. `glab mr view <branch> --output json` already returns the whole object.
- No new dependency: `approved` → `done` already makes that exact `gh pr view` call (`skills/task/references/host.md`), and requests cannot be opened without `gh` or `glab` in the first place. There is no host-free alternative — squash merge is the default, so the branch's commits are never ancestors of `main` and `git merge-base --is-ancestor` reports "not merged" for every squashed request.
- A request closed without merging is still `cancelled`, human only. Leave it alone.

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

### task: split the transitions into reference files [done, medium]

file: [split-the-transitions-into-reference-files.md](split-the-transitions-into-reference-files.md)

- `skills/task/SKILL.md` is loaded in full by all four skills, and **Transitions** is the largest section in it. A run executes one transition and pays for nine.
- Split the transitions into `references/` files, read at the moment the transition is chosen, the way `host.md` is read at the moment a request is opened. Move the conditional parts of **Configuration** out with them.
- Rename `references/host.md` to `references/pull-request.md`.
- `reduce skill files` cut 6.5% from prose and recorded that the rest of the weight is rule, not explanation, so only a structural change reaches it.

### link to pr [draft, medium]

- is it possible to add a link to pr in task file when pr is done?

### respond to comments in pr [draft, medium]

- what if there are comments in pr, how to feed them back to ai? Should ai read comments from pr and act on them?

### task: bring the branch up to date with main before review [done, medium]

file: [bring-the-branch-up-to-date-with-main-before-review.md](bring-the-branch-up-to-date-with-main-before-review.md)

Moved here from the dark-factory project's `merge master` entry.

- The problem is structural. With `commit_state_changes` on, every status change is a commit on `main`, so `main` moves on every pass. A task branch cut earlier is behind `main` by the time its review runs. This already happened: a request was cut from `main`, `origin/main` gained a commit touching the same four files, and the request conflicted.
- The consequence is worse than the conflict. The AI review reads `main...<branch>` and the checks run on the branch alone, so a clean review and green checks can describe code that will not land.
- Decision: before the AI review, on the route into `in_review`, merge `main` into the branch when `main` has moved since the branch was cut (`git merge-base --is-ancestor main <branch>` fails). Merge, not rebase: a rebase rewrites a branch that may already be pushed, and the protocol forbids rewriting history.
- Record it in `## AI review`: `base: main moved, merged <sha>`, or `base: up to date`. The line exists whenever the phase runs.
- Not a config key. The behaviour is what makes the review honest; a switch would review code that will not land.
- With no branch (`create_branch` off) there is nothing to merge: the work is already on `main`.
- A conflict stops the step. `git merge --abort`, leave the task where it is, and name the conflicting files. The protocol's git-error rule covers it.
- Answered in the dark-factory plan — merge only when `main` moved, not always (an always-merge adds an empty merge commit to every task); a conflict stops the pass, not just the task.
- Open: the protocol's **Lazy branches** section says nothing about a branch's base. This entry adds that rule, in the `in_progress` → `in_review` transition. Check `skills/task/references/implementing.md` first so the rule is not written twice.
- Verification: `git merge-base --is-ancestor main <branch>` already reports stale bases in the wild. A throwaway branch proves the merge path: cut it, add a commit on `main`, run the step, and confirm both a clean merge and an abort on a conflicting pair.

### task: only green checks reach in_review [done, medium]

file: [only-green-checks-reach-in-review.md](only-green-checks-reach-in-review.md)

- The problem: a driver can set `in_review` while the request's checks are still red. A reviewer then gets a branch that does not build.
- The rule, for a project with `create_pull_request` on: `in_progress` → `in_review` requires every check green. A driver that stops with checks red leaves the task at `in_progress` and records `checks failing: <names>` in the task file. A driver that gives up for good may set `in_review` red, but only with that record, so the human sees it at the gate.
- The protocol says nothing about how many fix rounds a driver tries or where it counts them. That is the driver's business: the factory's budget and counter live in the factory, and the protocol never reads them.
- Result: a branch reaches `in_review` green, or red with the failure recorded.
- Depends on nothing here. The factory's fix loop is a separate entry in `dark-factory-plugin`, which depends on this gate.
- Verification: one test asserting the gate text. A full two-pass check needs a request-enabled project, which this repo is not.