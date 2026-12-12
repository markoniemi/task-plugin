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

| Host | Open the request | Read the outcome |
| :- | :- | :- |
| GitHub | `gh pr create --fill --base <main_branch> --head <branch>` | `gh pr view <branch> --json state,mergedAt,reviewDecision` |
| GitLab | `glab mr create --fill --target-branch <main_branch> --source-branch <branch>` | `glab mr view <branch> --output json`, which returns the whole object |

One call answers both questions the host is ever asked: whether the request is
merged, and what the review decided. So make one. `reviewDecision` is GitHub's
field name; on GitLab read the merge state only, and treat its approvals as no
decision rather than guessing at a mapping.

## The outcome at `in_review`

With requests on, the human's decision is recorded on the host before the task
file hears about it, so read it there rather than ask for it a second time. The
agent copies a fact and judges nothing — and **it never writes `approved`**, which
stays the human's word. A merged request is the signal this rests on: nobody
merges a request they rejected.

| What the host says | What you do |
| :- | :- |
| merged | set `done` and delete the local branch, as `approved` → `done` describes |
| `reviewDecision: CHANGES_REQUESTED` | set `changes_requested` |
| `reviewDecision: APPROVED`, not merged | nothing: report that merging it is the human's, and leave the task at `in_review` |
| open, with no decision yet | nothing: report that the review is waiting |
| closed without merging | nothing: say so. That is `cancelled`, and `cancelled` is human only |

There is no agent path out of an approved, unmerged request, and that is the
design rather than an omission: merging is the human's in `approved` → `done` too,
and a factory that merged its own work on an approval it read off the host would
be deciding instead of transcribing. Report it every pass, for as long as it
takes.

A human who writes `approved` into the task file by hand is not stranded either:
`approved` → `done` keeps working exactly as it does with no request.

## Comments on an open request

While the request is open the task is `in_review`, and its comments are read there
and again at `changes_requested`. Read every comment on the request, not only the
review decision:

* GitHub, review and general comments: `gh pr view <branch> --json comments,reviews`.
* GitHub, inline comments: `gh api repos/{owner}/{repo}/pulls/<number>/comments`, where
  `<number>` is `gh pr view <branch> --json number`.
* GitHub, reply to an inline comment: `gh api -X POST repos/{owner}/{repo}/pulls/<number>/comments/<id>/replies -f body=<text>`.
* GitHub, reply to a general comment: `gh pr comment <number> --body <text>`.

GitLab: this protocol does not read or answer merge request comments yet. Say so in
the task file and leave them unread.

Act on every comment, and decline one only with a reason. Record each under
`## Comments` in the task file, on `main`, as `acted` or `declined: <reason>`. Reply on
the host to every comment, so the reviewer sees what happened to it. Change the branch
only: never resolve a thread or approve a request.

## Any other host is refused by name

Those two are the only hosts this protocol drives. A self-hosted GitHub or GitLab,
a Bitbucket repository, anything else: **stop before opening anything.** Name the
host, say the request has to be opened there by hand, and leave the task at
`in_progress` — a task at `in_review` with no request claims a review is waiting
that nobody can find.

The tool missing, or not authenticated: report it and stay where you are. Never
fall back to a local merge to get around a host you cannot drive, in any of these
cases.
