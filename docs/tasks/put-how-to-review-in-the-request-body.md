---
id: put-how-to-review-in-the-request-body
status: draft
priority: low
kind: feature
branch: feature/put-how-to-review-in-the-request-body
---

- Use case C in `docs/UseCases.md`: the branch carries work only, so the request's diff holds no task file and `## How to review` is not in the request. It is on `main` at a stable path, readable in a browser without a checkout, but a reviewer opens the request first and finds nothing telling them how to review it.
- Write the request body from the task file's `## How to review` when the request is opened, and refresh it when `changes_requested` → `in_review` pushes new commits. A reviewer reads the description before any diff, so the body is better placed than a file in the diff would be.
- `skills/task/references/host.md` opens with `--fill`, which fills title and body from the commits. Check first: `gh` may reject `--fill` together with `--body-file`, in which case `--fill` goes and the title comes from the task's heading. Roughly `gh pr create --title <title> --body-file <path> --base main --head <branch>`, `glab mr create --title <title> --description <text> --target-branch main --source-branch <branch>`, and `gh pr edit --body-file` for the refresh.
- The body is a copy of the section into another system, like a commit message, not a second copy of a rule. Generate it from the task file so there is one author.
- **Not** by moving the task file onto the branch, which is the obvious alternative and costs four things: a cancelled task's unmerged branch is deleted with `git branch -D`, taking the file and the description written before the branch existed; the task file stops being the source of truth for `status` and the brackets become the register instead; a task that writes no code never makes a branch, so the file's home would vary per task and not per configuration; and editing a branch file in GitHub's web editor adds a commit to the open request, so a human still could not set `approved` there after approving.
