---
id: take-the-review-outcome-from-the-host
status: planning
priority: medium
kind: feature
branch: feature/take-the-review-outcome-from-the-host
---

- Use case C in `docs/UseCases.md`, point 4: with `create_pull_request: true` the human approves the request on GitHub and then has to write `approved` into the task file on `main` by hand as well. Their decision ends up in two places and only the second one moves the pipeline, because the factory never merges a request.
- `in_review` → `approved` is a human's gate because the **decision** is theirs, not because a human has to type it. So let the agent transcribe what the host already recorded against a named reviewer with a timestamp — it copies a fact and judges nothing. Deciding stays out of reach: nothing here lets the agent approve, and the AI review still never sets `approved`.
- A merged request is the stronger signal and needs no new rule about approvals at all: nobody merges a request they rejected. So with a request, a merged request should take `in_review` straight to `done`, and `approved` becomes a state this configuration never occupies.
- That alone only automates the path that ends a task. A human who requests changes still leaves the task at `in_review` forever, and `changes_requested` → `in_review` is already the agent's transition, so that is the path with work waiting behind it. Read `reviewDecision` in the same call and both paths are covered: `gh pr view <branch> --json state,mergedAt,reviewDecision`. `glab mr view <branch> --output json` already returns the whole object.
- No new dependency: `approved` → `done` already makes that exact `gh pr view` call (`skills/task/references/host.md`), and requests cannot be opened without `gh` or `glab` in the first place. There is no host-free alternative — squash merge is the default, so the branch's commits are never ancestors of `main` and `git merge-base --is-ancestor` reports "not merged" for every squashed request.
- A request closed without merging is still `cancelled`, human only. Leave it alone.
