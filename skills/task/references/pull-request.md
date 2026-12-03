# The host, when requests are on

Read this when `create_pull_request` is on and a transition in
`skills/task/SKILL.md` sends you here. With requests off, nothing in this file
applies and `pull_request_url` is ignored.

`pull_request_url` names the host, and only `github.com` and `gitlab.com` can be
driven: any other host — a self-hosted GitHub or GitLab, a Bitbucket repository —
is **refused by name** rather than attempted. A value replaces the derivation
below; it opens nothing `create_pull_request` has not permitted.

## Which host, and which tool

Read `pull_request_url` from the `Tasks.md` frontmatter (see **Configuration**):

| `pull_request_url` | The host |
| :- | :- |
| empty, or absent | `git remote get-url origin` |
| set | that URL, and `origin` is not consulted |

Then the tool comes from the host, whichever way it was resolved: a `github.com`
host uses `gh`, a `gitlab.com` host uses `glab`. GitLab calls the request a merge
request.

| Host | Open the request | Check it is merged |
| :- | :- | :- |
| GitHub | `gh pr create --fill --base main --head <branch>` | `gh pr view <branch> --json state,mergedAt` |
| GitLab | `glab mr create --fill --target-branch main --source-branch <branch>` | `glab mr view <branch> --output json` |

## Any other host is refused by name

Those two are the only hosts this protocol drives. A self-hosted GitHub or GitLab,
a Bitbucket repository, anything else: **stop before opening anything.** Name the
host, say the request has to be opened there by hand, and leave the task at
`in_progress` — a task at `in_review` with no request claims a review is waiting
that nobody can find.

The tool missing, or not authenticated: report it and stay where you are. Never
fall back to a local merge to get around a host you cannot drive, in any of these
cases.
