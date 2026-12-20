# Unit tests for the `task` plugin.
#
#   powershell -File tests/Test-Plugin.ps1              failures and totals only
#   powershell -File tests/Test-Plugin.ps1 -Detailed    every case, by section
#
# Plain PowerShell: Pester is not assumed to be installed. Exits 1 on any failure.
#
# Quiet is the default because the agent is what runs this suite, and 65 passing
# lines tell it nothing it can act on. CI passes -Detailed, where a full log is
# worth having. Everything goes to the output stream, never to the host, so a
# caller can filter it.

param([switch] $Detailed)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)

$script:Passed = 0
$script:Failed = 0
$script:Skipped = 0

function Write-Section {
    param([string] $Name)

    if ($Detailed) { Write-Output $Name }
}

function Test-Case {
    param([string] $Name, [scriptblock] $Body)

    try {
        & $Body
        $script:Passed++
        if ($Detailed) { Write-Output "  PASS  $Name" }
    }
    catch {
        $script:Failed++
        Write-Output "  FAIL  $Name"
        Write-Output "        $($_.Exception.Message)"
    }
}

function Skip-Case {
    param([string] $Name, [string] $Reason)

    # A skip always prints: it is the one line that says a case did not run.
    $script:Skipped++
    Write-Output "  SKIP  $Name ($Reason)"
}

function Assert-True {
    param([bool] $Condition, [string] $Message)

    if (-not $Condition) { throw $Message }
}

function Assert-Equal {
    param($Expected, $Actual, [string] $Message)

    if ($Expected -ne $Actual) { throw "$Message - expected '$Expected', got '$Actual'" }
}

function Get-JsonFile {
    param([string] $RelativePath)

    $path = Join-Path $root $RelativePath
    Assert-True (Test-Path $path) "$RelativePath is missing"
    return (Get-Content $path -Raw | ConvertFrom-Json)
}

function Get-SkillFrontmatter {
    param([string] $SkillName)

    $path = Join-Path $root "skills/$SkillName/SKILL.md"
    Assert-True (Test-Path $path) "skills/$SkillName/SKILL.md is missing"

    $lines = Get-Content $path
    Assert-Equal '---' $lines[0].Trim() "skills/$SkillName/SKILL.md must start with frontmatter"

    $fields = @{}
    for ($i = 1; $i -lt $lines.Count; $i++) {
        if ($lines[$i].Trim() -eq '---') { return $fields }
        if ($lines[$i] -match '^([A-Za-z0-9_-]+):\s*(.*)$') {
            $fields[$matches[1]] = $matches[2].Trim()
        }
    }
    throw "skills/$SkillName/SKILL.md has no closing frontmatter delimiter"
}

function Get-ProtocolFile {
    # The protocol is skills/task/SKILL.md plus the reference files its Transitions
    # index points at. Discovered rather than listed, so a new reference file is
    # covered by every assertion below the moment it is added.
    $paths = @(Join-Path $root 'skills/task/SKILL.md')
    return $paths + @(Get-ChildItem (Join-Path $root 'skills/task/references') -Filter '*.md' |
                      Sort-Object Name | ForEach-Object { $_.FullName })
}

function Get-ProtocolText {
    # Those files joined. Every assertion that a rule is *present* reads this, so
    # moving a rule from the protocol into a reference file cannot look like
    # deleting it. An assertion about *where* a rule lives names its file instead.
    return ((Get-ProtocolFile | ForEach-Object { (Get-Content $_ -Raw) -replace "`r`n", "`n" }) -join "`n")
}

function Get-Transition {
    param([string] $From, [string] $To)

    # One transition's block, from whichever file holds it: its bold heading up to
    # the next bold heading, the next section, or the end of the file. The index
    # line in SKILL.md and the detail in references/ both match their transition,
    # so the longest match is the one carrying the rules.
    $pattern = '(?s)\n\*\*\x60?' + [regex]::Escape($From) + '.{0,40}' + [regex]::Escape($To) +
               '(.*?)(?=\n\*\*\x60|\n##\s|\z)'
    $best = ''
    foreach ($path in Get-ProtocolFile) {
        $text = (Get-Content $path -Raw) -replace "`r`n", "`n"
        $found = [regex]::Match($text, $pattern)
        if ($found.Success -and $found.Value.Length -gt $best.Length) { $best = $found.Value }
    }
    return $best
}

$skillNames = @('task', 'next-task', 'clean-tasks', 'init')

Write-Section 'plugin manifest'

Test-Case 'plugin.json declares the plugin as `task`' {
    $manifest = Get-JsonFile '.claude-plugin/plugin.json'
    Assert-Equal 'task' $manifest.name 'plugin name'
    Assert-True (-not [string]::IsNullOrWhiteSpace($manifest.version)) 'version must be set'
    Assert-True (-not [string]::IsNullOrWhiteSpace($manifest.description)) 'description must be set'
    Assert-True (-not [string]::IsNullOrWhiteSpace($manifest.author.name)) 'author.name must be set'
}

Write-Section 'marketplace manifest'

Test-Case 'marketplace.json lists the plugin at the repository root' {
    $marketplace = Get-JsonFile '.claude-plugin/marketplace.json'
    Assert-Equal 'task-plugin' $marketplace.name 'marketplace name'
    Assert-True (-not [string]::IsNullOrWhiteSpace($marketplace.owner.name)) 'owner.name must be set'
    Assert-True (-not [string]::IsNullOrWhiteSpace($marketplace.description)) 'description must be set'

    $entries = @($marketplace.plugins)
    Assert-Equal 1 $entries.Count 'one plugin entry'
    Assert-Equal 'task' $entries[0].name 'entry name'
    Assert-Equal './' $entries[0].source 'entry source'
}

Write-Section 'skills'

foreach ($name in $skillNames) {
    $skill = $name
    Test-Case "skills/$skill/SKILL.md has frontmatter naming the skill" {
        $fields = Get-SkillFrontmatter $skill
        Assert-Equal $skill $fields['name'] "frontmatter name of $skill"
        Assert-True (-not [string]::IsNullOrWhiteSpace($fields['description'])) "description of $skill must be set"
    }
}

Test-Case 'the task skill takes the task name as an argument' {
    $body = Get-Content (Join-Path $root 'skills/task/SKILL.md') -Raw
    Assert-True ($body -match '\$ARGUMENTS') 'skills/task/SKILL.md must reference $ARGUMENTS'
}

Write-Section 'protocol carried over from AGENTS.md'

Test-Case 'every status name survives in the task skill' {
    $body = Get-Content (Join-Path $root 'skills/task/SKILL.md') -Raw
    foreach ($status in @('draft', 'planning', 'plan_review', 'planned',
                          'in_progress', 'in_review', 'changes_requested',
                          'approved', 'done', 'cancelled')) {
        Assert-True ($body -match [regex]::Escape($status)) "status '$status' is missing"
    }
}

Test-Case 'the task skill states the task file shape and the backlog mirror' {
    $body = Get-Content (Join-Path $root 'skills/task/SKILL.md') -Raw
    foreach ($rule in @('Tasks.md', 'branch:', 'priority:')) {
        Assert-True ($body -match [regex]::Escape($rule)) "rule '$rule' is missing"
    }
}

Test-Case 'next-task states the selection rule' {
    $body = Get-Content (Join-Path $root 'skills/next-task/SKILL.md') -Raw
    Assert-True ($body -match 'file:') 'next-task must skip entries that already have a file: line'
    Assert-True ($body -match 'priority') 'next-task must order by priority'
}

Test-Case 'clean-tasks keeps its two guards' {
    $body = Get-Content (Join-Path $root 'skills/clean-tasks/SKILL.md') -Raw
    Assert-True ($body -match 'done') 'clean-tasks must only delete done tasks'
    Assert-True ($body -match 'never') 'clean-tasks must keep the "never on your own" guard'
}

Write-Section 'the plugin replaces docs/tasks/AGENTS.md'

Test-Case 'docs/tasks/AGENTS.md is deleted' {
    Assert-True (-not (Test-Path (Join-Path $root 'docs/tasks/AGENTS.md'))) 'docs/tasks/AGENTS.md still exists'
}

Test-Case 'no living file names AGENTS.md as the rules' {
    # Task files are records of work already done and may mention it as history;
    # the files a reader is sent to for the rules may not.
    # The plugin's own README is exempt: it says there is no AGENTS.md, which is
    # the point.
    $living = @((Join-Path $root 'docs/tasks/README.md'), (Join-Path $root 'CLAUDE.md'))

    $hits = @(Select-String -Path $living -Pattern 'AGENTS\.md' |
        ForEach-Object { "$($_.Filename):$($_.LineNumber)" })

    # In Tasks.md only the preamble counts, not the backlog entries' own wording.
    $lines = Get-Content (Join-Path $root 'docs/tasks/Tasks.md')
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^##\s+Backlog') { break }
        if ($lines[$i] -match 'AGENTS\.md') { $hits += "Tasks.md:$($i + 1)" }
    }

    if ($hits.Count -gt 0) {
        throw "AGENTS.md is still named as the rules in $($hits -join ', ')"
    }
}

$script:ConfigDefaults = @{ create_branch = $true; create_pull_request = $false
                            squash_on_merge = $true; commit_state_changes = $true
                            pull_request_url = '' }
# Four keys are booleans and one is a string, so "a bad value" means something
# different per key. See Configuration in skills/task/SKILL.md.
$script:ConfigTypes = @{ create_branch = 'boolean'; create_pull_request = 'boolean'
                         squash_on_merge = 'boolean'; commit_state_changes = 'boolean'
                         pull_request_url = 'string' }

function Get-TaskConfig {
    param([string] $Text)

    $config = @{}
    foreach ($key in $script:ConfigDefaults.Keys) { $config[$key] = $script:ConfigDefaults[$key] }

    $lines = $Text -split "`r?`n"
    if ($lines.Count -eq 0 -or $lines[0].Trim() -ne '---') { return $config }

    for ($i = 1; $i -lt $lines.Count; $i++) {
        if ($lines[$i].Trim() -eq '---') { return $config }
        if ($lines[$i] -match '^([A-Za-z0-9_-]+):\s*(\S+)\s*$') {
            $key = $matches[1]
            $value = $matches[2]
            if (-not $config.ContainsKey($key)) { continue }
            if ($script:ConfigTypes[$key] -eq 'string') { $config[$key] = $value; continue }
            if ($value -eq 'true') { $config[$key] = $true }
            elseif ($value -eq 'false') { $config[$key] = $false }
            else { throw "$key must be true or false, not '$value'" }
        }
    }
    throw 'the frontmatter has no closing delimiter'
}

Write-Section 'heading-derived task ids'

function Get-TaskSlug {
    param([string] $Heading)

    return ($Heading.ToLowerInvariant() -replace '[^a-z0-9]+', '-').Trim('-')
}

function Test-TaskSlug {
    param([string] $Slug)

    return ($Slug -cmatch '^[a-z0-9][a-z0-9-]*[a-z0-9]$') -and ($Slug.Length -le 60)
}

function Get-TaskFiles {
    $dir = Join-Path $root 'docs/tasks'
    if (-not (Test-Path $dir)) { return @() }

    return @(Get-ChildItem -Path $dir -Filter '*.md' -File |
        Where-Object { $_.Name -ne 'README.md' -and $_.Name -ne 'Tasks.md' })
}

function Get-Frontmatter {
    param([string] $Path)

    $lines = Get-Content $Path
    Assert-Equal '---' $lines[0].Trim() "$Path must start with frontmatter"

    $fields = @{}
    for ($i = 1; $i -lt $lines.Count; $i++) {
        if ($lines[$i].Trim() -eq '---') { return $fields }
        if ($lines[$i] -match '^([A-Za-z0-9_-]+):\s*(.*)$') {
            $fields[$matches[1]] = $matches[2].Trim()
        }
    }
    throw "$Path has no closing frontmatter delimiter"
}

Test-Case 'the protocol states the slug rule and the stop-and-ask' {
    $body = Get-Content (Join-Path $root 'skills/task/SKILL.md') -Raw
    Assert-True ($body -match [regex]::Escape('^[a-z0-9][a-z0-9-]*[a-z0-9]$')) 'the slug pattern is missing'
    # The phrase may be wrapped across lines, so match across whitespace.
    Assert-True ($body -match 'ask\s+the\s+human\s+to\s+edit\s+the\s+heading') 'the stop-and-ask on a bad heading is missing'
}

Test-Case 'no skill prescribes the numbered scheme any more' {
    foreach ($name in @('task', 'next-task')) {
        $body = Get-Content (Join-Path $root "skills/$name/SKILL.md") -Raw
        foreach ($dead in @('task-NNN', 'task/NNN-', 'next free number')) {
            Assert-True (-not ($body -match [regex]::Escape($dead))) "skills/$name/SKILL.md still prescribes '$dead'"
        }
    }
}

Test-Case 'the protocol states which files are task files' {
    $body = Get-Content (Join-Path $root 'skills/task/SKILL.md') -Raw
    Assert-True ($body -match [regex]::Escape('*.md')) 'the scan rule must name every *.md'
    Assert-True ($body -match 'except') 'the scan rule must state an exception'
    Assert-True ($body -match 'README\.md' -and $body -match 'Tasks\.md') 'README.md and Tasks.md must be excluded'
}

Test-Case 'every task file states id, status, priority and branch' {
    # An empty task directory is a legal state, and this assertion used to deny it:
    # every task may have been cleaned, leaving a backlog of drafts and no task
    # file at all. What must hold is that each file present carries the keys.
    Assert-True (Test-Path (Join-Path $root 'docs/tasks')) 'docs/tasks is missing'
    $files = Get-TaskFiles

    # branch: is there only when the project permits a branch per task.
    $keys = @('id', 'status', 'priority')
    if ((Get-TaskConfig (Get-Content (Join-Path $root 'docs/tasks/Tasks.md') -Raw))['create_branch']) {
        $keys += 'branch'
    }

    $statuses = @('draft', 'planning', 'plan_review', 'planned', 'in_progress',
                  'in_review', 'changes_requested', 'approved', 'done', 'cancelled')
    foreach ($file in $files) {
        $fm = Get-Frontmatter $file.FullName
        foreach ($key in $keys) {
            Assert-True ($fm.ContainsKey($key)) "$($file.Name) has no $key"
        }
        Assert-True ($statuses -contains $fm['status']) "$($file.Name) has an unknown status '$($fm['status'])'"
        Assert-True (@('high', 'medium', 'low') -contains $fm['priority']) "$($file.Name) has an unknown priority '$($fm['priority'])'"
    }
}

Test-Case 'every task id is its file name' {
    foreach ($file in (Get-TaskFiles)) {
        $fm = Get-Frontmatter $file.FullName
        $id = $fm['id']
        Assert-Equal $file.BaseName $id "$($file.Name): id must equal the file name"
        Assert-True (Test-TaskSlug $id) "$($file.Name): id '$id' does not match the slug rule"
        Assert-True (-not ($id -cmatch '^task-\d{3}$')) "$($file.Name): the numbered scheme is gone, id '$id' revives it"
    }
}

$git = Get-Command git -ErrorAction SilentlyContinue
if ($git) {
    Test-Case 'every branch name is a legal git ref' {
        foreach ($file in (Get-TaskFiles)) {
            $branch = (Get-Frontmatter $file.FullName)['branch']
            if ([string]::IsNullOrWhiteSpace($branch)) { continue }
            $null = & $git.Source check-ref-format "refs/heads/$branch"
            if ($LASTEXITCODE -ne 0) { throw "$($file.Name): '$branch' is not a legal branch name" }
        }
    }
}
else {
    Skip-Case 'every branch name is a legal git ref' 'git is not on PATH'
}

Test-Case 'slug derivation follows the rule' {
    $cases = @(
        @{ Heading = 'task id/name';           Slug = 'task-id-name' },
        @{ Heading = 'feature vs task';        Slug = 'feature-vs-task' },
        @{ Heading = '  Spaces  and--dashes '; Slug = 'spaces-and-dashes' },
        @{ Heading = 'C# & .NET';              Slug = 'c-net' }
    )
    foreach ($case in $cases) {
        $slug = Get-TaskSlug $case.Heading
        Assert-Equal $case.Slug $slug "slug of '$($case.Heading)'"
        Assert-True (Test-TaskSlug $slug) "slug '$slug' must pass the rule"
    }
}

Test-Case 'a heading that cannot make a slug is rejected' {
    Assert-True (-not (Test-TaskSlug (Get-TaskSlug '???'))) 'a heading with no letters or digits must be rejected'
    Assert-True (-not (Test-TaskSlug (Get-TaskSlug 'a'))) 'a one-character slug must be rejected'
    Assert-True (-not (Test-TaskSlug ('x' * 61))) 'a slug longer than 60 characters must be rejected'
}

Write-Section 'plugin configuration'


Test-Case 'the manifest declares no configuration of its own' {
    # Tasks.md frontmatter is the only place a value is configured. A userConfig
    # block would be a second home for the same four keys, answered per machine,
    # which the protocol no longer reads and a second agent could not see.
    $manifest = Get-JsonFile '.claude-plugin/plugin.json'
    Assert-True ($null -eq $manifest.userConfig) 'plugin.json must declare no userConfig'
}

Test-Case 'the protocol table states every key and its default' {
    # The defaults used to be asserted against the manifest. The protocol table is
    # now the only place they are written down, so it is the only place to guard.
    $body = (Get-Content (Join-Path $root 'skills/task/SKILL.md') -Raw) -replace "`r`n", "`n"
    foreach ($key in $script:ConfigDefaults.Keys) {
        $default = if ($script:ConfigTypes[$key] -eq 'string') { '""' }
                   elseif ($script:ConfigDefaults[$key]) { 'true' }
                   else { 'false' }
        $row = '\|\s*`' + [regex]::Escape($key) + '`\s*\|\s*`' + [regex]::Escape($default) + '`\s*\|'
        Assert-True ($body -match $row) "the defaults table must state $key as $default"
    }
}

Test-Case 'the protocol states the keys and the precedence' {
    $body = Get-Content (Join-Path $root 'skills/task/SKILL.md') -Raw
    foreach ($rule in @('create_branch', 'create_pull_request', 'squash_on_merge',
                        'commit_state_changes',
                        'Tasks.md', 'frontmatter', 'recedence')) {
        Assert-True ($body -match [regex]::Escape($rule)) "the configuration section must state '$rule'"
    }
    Assert-True (-not ($body -match 'user_config')) 'the protocol must read no per-machine configuration layer'
}

Test-Case 'the protocol states that a key is a ceiling, not a default' {
    $body = Get-Content (Join-Path $root 'skills/task/SKILL.md') -Raw
    Assert-True ($body -match 'ceiling') 'the ceiling reading is missing'
    Assert-True ($body -match 'contradiction') 'the create_pull_request without create_branch case is missing'
}

Test-Case 'the protocol states both sides of commit_state_changes' {
    # The key is only useful if both readings are written down: what a status-only
    # change is, and what carries it when it is not its own commit.
    $body = Get-ProtocolText
    Assert-True ($body -match 'status-only') 'the protocol must say what a status-only change is'
    Assert-True ($body -match 'next\s+commit\s+that\s+has\s+content') 'the protocol must say what carries the change when it is not its own commit'
    Assert-True ($body -match '(?s)Lazy branches.{0,600}commit_state_changes') 'Lazy branches must say a status change alone is not something to commit'
    Assert-True ($body -match '(?s)in_progress.{0,200}commit_state_changes') 'planned -> in_progress must make the commit on main conditional'
}

Test-Case 'the route into in_review brings the branch up to date with main' {
    # A branch cut earlier is behind main once main has moved, and the review reads
    # the branch alone. The step must test for it, merge rather than rebase, and
    # record the outcome where the reviewer reads.
    $text = Get-Content -Raw -Path (Join-Path $root 'skills/task/references/implementing.md')
    Assert-True ($text -match [regex]::Escape('merge-base --is-ancestor origin/<main_branch> <branch>')) 'implementing.md must test whether the remote main moved with merge-base --is-ancestor'
    Assert-True ($text -match 'never a rebase') 'implementing.md must say the base is merged, never rebased'
    Assert-True ($text -match 'base: main moved, merged <sha>') 'implementing.md must name the recorded base line when main moved'
    Assert-True ($text -match 'base: up to date') 'implementing.md must name the recorded base line when main did not move'
}

Test-Case 'an open request is read for comments, and every comment is answered' {
    # Comments are the reviewer's words; a silent pass would leave them unanswered.
    # The host reference must name the GitHub read and reply commands, and the
    # implementing rule must say every comment is acted on or declined, and answered.
    $hostDoc = Get-Content -Raw -Path (Join-Path $root 'skills/task/references/pull-request.md')
    $impl = Get-Content -Raw -Path (Join-Path $root 'skills/task/references/implementing.md')
    Assert-True ($hostDoc -match [regex]::Escape('pulls/<number>/comments')) 'pull-request.md must name the GitHub inline comment list'
    Assert-True ($hostDoc -match [regex]::Escape('/replies')) 'pull-request.md must name the GitHub reply to an inline comment'
    Assert-True ($impl -match 'acts?' -and $impl -match 'declin') 'implementing.md must say each comment is acted on or declined'
    Assert-True ($impl -match 'reply on the host') 'implementing.md must say every comment is answered on the host'
}

Test-Case 'main_branch names the state branch, defaults to main, and is validated' {
    # Commands must use the configured branch, not a literal main, or a project on
    # master or develop cannot run the protocol. The key must be in the table, the
    # precedence block, and validated with git check-ref-format.
    $body = (Get-Content (Join-Path $root 'skills/task/SKILL.md') -Raw) -replace "`r`n", "`n"
    Assert-True ($body -match '(?m)^\|\s*`main_branch`\s*\|\s*`main`\s*\|') 'SKILL.md must list main_branch with default main in the Configuration table'
    Assert-True ($body -match '(?m)^   main_branch: main$') 'the precedence block must show main_branch: main'
    Assert-True ($body -match [regex]::Escape('git check-ref-format --branch')) 'SKILL.md must validate main_branch with git check-ref-format --branch'
    $impl = Get-Content -Raw -Path (Join-Path $root 'skills/task/references/implementing.md')
    $prs = Get-Content -Raw -Path (Join-Path $root 'skills/task/references/pull-request.md')
    Assert-True ($impl -match [regex]::Escape('git merge origin/<main_branch>')) 'implementing.md must merge origin/<main_branch>, not local main'
    $protocol = Get-ProtocolText
    Assert-True ($protocol -match ([regex]::Escape('`origin/<main_branch>` when the remote has that branch') -replace '\\ ', '\s+')) 'Lazy branches must cut the branch from origin/<main_branch>'
    Assert-True ($prs -match [regex]::Escape('--base <main_branch>')) 'pull-request.md must open the request against <main_branch>'
}

Test-Case 'in_review is set only with every check green, or the failure recorded' {
    # A red check must not reach a reviewer silently: the task stays in_progress,
    # or it goes to in_review with the failing checks named in the task file.
    $text = Get-Content -Raw -Path (Join-Path $root 'skills/task/references/implementing.md')
    Assert-True ($text -match 'checks failing:') 'implementing.md must record a red check as checks failing: <names>'
    Assert-True ($text -match 'every check is green') 'implementing.md must require every check green before in_review'
}

Test-Case 'commit_state_changes off never rewrites what is already committed' {
    $body = Get-ProtocolText
    Assert-True ($body -match 'reset,\s+amended\s+or\s+force-pushed') 'the protocol must forbid collapsing a commit that is already made'
}

Test-Case 'the branch path survives the rewrite' {
    $body = Get-ProtocolText
    # Wrapped prose: match across whitespace, so the test does not dictate the wrap.
    Assert-True ($body -match 'create\s+the\s+branch\s+named\s+in') 'the protocol must still create the branch named in branch:'
    Assert-True ($body -match 'fast-forward') 'the local merge must still be stated'
}

Test-Case 'the request path names both hosts and their commands' {
    # The request path is in a file the protocol names rather than in the protocol:
    # create_pull_request is off by default, so those words are not worth reading on
    # every invocation. The whole protocol is searched, or moving it would look like
    # deleting it.
    $both = Get-ProtocolText
    foreach ($rule in @('gh pr create', 'gh pr view', 'glab mr create', 'glab mr view',
                        'reviewDecision', 'origin')) {
        Assert-True ($both -match [regex]::Escape($rule)) "the request path must name '$rule'"
    }
    Assert-True (-not ($both -match 'uses no pull requests')) 'the "no pull requests" sentence must be gone'
}

Test-Case 'both transitions that need the host file name it' {
    # Moving the request path out is the one cut that could make the agent do less
    # rather than say less: it only works if the transition that needs the file says
    # so at the moment it needs it. The file was host.md until the transitions were
    # split out beside it; nothing may point at the old name.
    Assert-True (Test-Path (Join-Path $root 'skills/task/references/pull-request.md')) 'skills/task/references/pull-request.md is missing'
    Assert-True (-not (Test-Path (Join-Path $root 'skills/task/references/host.md'))) 'references/host.md is back; it was renamed to pull-request.md'
    $body = (Get-Content (Join-Path $root 'skills/task/SKILL.md') -Raw) -replace "`r`n", "`n"
    Assert-True (-not ($body -match '(?m)^##\s+The host')) 'the request path must not be back in the protocol'
    Assert-True (-not ((Get-ProtocolText) -match 'references/host\.md')) 'the protocol still names references/host.md'

    foreach ($pair in @(@('in_progress', 'in_review'), @('approved', 'done'))) {
        $step = Get-Transition $pair[0] $pair[1]
        Assert-True ($step.Length -gt 0) "the $($pair[0]) to $($pair[1]) transition was not found"
        Assert-True ($step -match 'references/pull-request\.md') "the $($pair[0]) to $($pair[1]) transition must name references/pull-request.md"
    }
}

Test-Case 'every request outcome is written down' {
    # Four outcomes, and the agent acts on two. The two it must not act on are the
    # ones a pass meets most often - a review that has not happened yet, and an
    # approved request nobody merged - so leaving them to be worked out is what
    # produces an agent that merges on its own initiative.
    $both = Get-ProtocolText
    foreach ($rule in @('reviewDecision', 'CHANGES_REQUESTED', 'closed without merging')) {
        Assert-True ($both -match [regex]::Escape($rule)) "the request outcome must name '$rule'"
    }
    Assert-True ($both -match '(?s)merged.{0,120}\x60done\x60') 'a merged request must land the task at done'
    Assert-True ($both -match '(?s)CHANGES_REQUESTED.{0,100}\x60changes_requested\x60') 'a rejected request must go to changes_requested'
    Assert-True ($both -match '(?s)APPROVED.{0,200}\x60in_review\x60') 'an approved request nobody merged must stay at in_review'
}

Test-Case 'nothing tells the agent to set approved' {
    # The status reserved for a human, and the one this design had to route around:
    # a merged request goes to done directly, so no transcription of an APPROVED
    # review into approved exists anywhere. Phrased on the whole protocol rather
    # than on one section, because the sentence that matters lives in a reference
    # file and the rule it guards belongs to all of them.
    $both = Get-ProtocolText
    Assert-True ($both -match 'never\s+writes\s+\x60approved\x60') 'the protocol must say the agent never writes approved'
    Assert-True (-not ($both -match '(?i)sets?\s+\x60?approved')) 'nothing in the protocol may tell the agent to set approved'
}

Test-Case 'the approved to done transition states both merge shapes' {
    # squash_on_merge only means anything where the agent merges itself, so the
    # commands and the no-ops belong in that transition, not just in the table.
    $step = Get-Transition 'approved' 'done'
    Assert-True ($step.Length -gt 0) 'the approved to done transition was not found'

    foreach ($rule in @('squash_on_merge', 'git merge --squash', 'git branch -D',
                        'git branch -d', 'fast-forward')) {
        Assert-True ($step -match [regex]::Escape($rule)) "the transition must state '$rule'"
    }
    # The squashed commit's message belongs to the project, not to this plugin: the
    # command takes a message, and the protocol says nothing about its shape.
    Assert-True ($step -match [regex]::Escape('git commit -m "<message>"')) 'the squash must commit with a message of its own'
    foreach ($template in @('-m "<kind>', '<kind>: <title>', '<kind>: <id>')) {
        Assert-True (-not ($step -match [regex]::Escape($template))) "the transition must not template the message with '$template'"
    }
    # The two paths the agent does not merge on must say the key decides nothing,
    # or the agent is left to guess at squashing a history it does not own.
    Assert-True ($step -match 'the host merges it, not you') 'the request path must still be the host-s'
    Assert-True (-not ($step -match 'gh pr merge')) 'the agent must not merge the request itself'
}

Test-Case 'the squashed commit message is the project-s, not the plugin-s' {
    # The protocol says nothing about the message's shape: the agent writes it the
    # way it writes any commit in the repository. Rules about subjects, moods,
    # lengths or type prefixes belong to the project, so the protocol must not grow
    # them - and it must not spend the tokens either, since it is read every time.
    $step = Get-Transition 'approved' 'done'
    Assert-True ($step.Length -gt 0) 'the approved to done transition was not found'

    foreach ($prescription in @('Conventional Commit', 'imperative', 'subject line',
                                '50 char', '72 char', 'backlog heading')) {
        Assert-True (-not ($step -match [regex]::Escape($prescription))) "the transition must not prescribe '$prescription'"
    }

    # Where the knowledge does belong: the human-facing README, which is read by a
    # person once rather than by the agent on every invocation.
    $readme = Get-Content (Join-Path $root 'docs/tasks/README.md') -Raw
    Assert-True ($readme -match 'conventions') 'docs/tasks/README.md must say the message follows the project-s conventions'
    Assert-True ($readme -match 'CLAUDE\.md') 'docs/tasks/README.md must name where a project states a format'
}

Test-Case 'cancelling is human-only and never rewrites what landed' {
    # The whole value of the status is that it costs nothing to set. An agent that
    # cancels by itself, or that reverts main to make a cancellation true, makes it
    # expensive instead. The gate is whole in the index; the cleanup it leads to is
    # in a reference file, so both are read.
    $step = Get-Transition 'any' 'cancelled'
    Assert-True ($step.Length -gt 0) 'the cancelled transition was not found'
    Assert-True ($step -match 'human only') 'cancelling must be stated as human only'

    $pickup = [regex]::Match((Get-ProtocolText), '(?s)\n\*\*Picking a \x60cancelled\x60 task up(.*?)(?=\n##\s|\z)').Value
    Assert-True ($pickup.Length -gt 0) 'the rules for picking a cancelled task up were not found'
    Assert-True ($pickup -match 'git branch -D') 'the unmerged branch must be deleted'
    Assert-True ($pickup -match 'Never revert') 'the cleanup must refuse to undo what landed'

    # Naming git revert to hand it to the human is the point; prescribing it as a
    # command of this transition is what must not happen. Commands this protocol
    # tells the agent to run are in fenced blocks, so that is where to look.
    foreach ($block in [regex]::Matches(($step + "`n" + $pickup), '(?s)\x60\x60\x60(.*?)\x60\x60\x60')) {
        foreach ($forbidden in @('git revert', 'git reset', 'git push')) {
            Assert-True (-not ($block.Groups[1].Value -match [regex]::Escape($forbidden))) "the cancelled transition prescribes '$forbidden'"
        }
    }
}

Test-Case 'clean-tasks deletes cancelled tasks and keeps the done guard' {
    $body = Get-Content (Join-Path $root 'skills/clean-tasks/SKILL.md') -Raw
    Assert-True ($body -match 'cancelled') 'clean-tasks must name the cancelled status'
    # The check that a rule outlives its task file is the skill's reason to exist;
    # exempting cancelled tasks must not quietly exempt everything.
    Assert-True ($body -match 'written down') 'clean-tasks must keep the check that a rule is written down'
    Assert-True ($body -match 'only when a human|Only when you ask|when a human\s+asks') 'clean-tasks must stay human-triggered'
}

Test-Case 'clean-tasks is one commit for the whole cleanup' {
    # Deleting a spent record is not a change to the project, so the cleanup is one
    # commit however many tasks it covers. The three places that say so must agree.
    $clean = (Get-Content (Join-Path $root 'skills/clean-tasks/SKILL.md') -Raw) -replace "`r`n", "`n"
    Assert-True ($clean -match '\*\*one\s+commit\*\*') 'clean-tasks must state that the cleanup is one commit'
    Assert-True (-not ($clean -match 'one\s+commit\s+per\s+task')) 'clean-tasks must not ask for a commit per task'
    Assert-True ($clean -match 'own\s+commit') 'clean-tasks must keep writing a missing rule down in its own commit'

    foreach ($path in @('README.md', 'docs/tasks/README.md')) {
        $text = (Get-Content (Join-Path $root $path) -Raw) -replace "`r`n", "`n"
        Assert-True ($text -match 'one\s+commit') "$path must say the cleanup is one commit"
        Assert-True (-not ($text -match 'one\s+commit\s+each')) "$path still promises a commit per task"
    }
}

Test-Case 'the sections the other skills point at still exist' {
    # Cutting prose is cheap to get wrong: these headings are referred to by name,
    # from this file and from the other three skills.
    $sections = @{
        'skills/task/SKILL.md'               = @('Task files', 'Kinds', 'Creating a task', 'Backlog mirror',
                                                 'Where the state lives', 'Configuration', 'Transitions')
        'skills/task/references/branches.md' = @('Where the state lives with a branch', 'Lazy branches', 'The merge')
    }
    foreach ($path in $sections.Keys) {
        $body = (Get-Content (Join-Path $root $path) -Raw) -replace "`r`n", "`n"
        foreach ($section in $sections[$path]) {
            $found = $body -match ('(?m)^##\s+' + [regex]::Escape($section) + '\s*$')
            Assert-True $found "$path lost its '$section' section"
        }
    }
}

Test-Case 'every skill file stays within its budget' {
    # Every one of the four skills loads skills/task/SKILL.md in full, so its size is
    # the floor cost of any task operation. It went from 14,031 to 19,748 chars in the
    # three weeks after docs/context-audit.md measured it - no single change was
    # unreasonable, and nothing noticed the sum. These ceilings are a prompt to think,
    # not a wall: a rule worth its tokens is worth raising a number here deliberately,
    # in the same commit that adds it.
    #
    # SKILL.md is 15,453 since the transitions moved into references/. Those files
    # are read one at a time, by the transition that needs one, so they have their
    # own ceilings - and the whole protocol has one too, because per-file ceilings
    # alone can be met by adding another file.
    #
    # The sizes are bytes as checked out on Windows, where core.autocrlf costs a
    # byte per line: measure with (Get-Item <path>).Length on a clean tree, never on
    # a working copy whose line endings you have changed, or the number moves under
    # you by the file's line count.
    #
    # SKILL.md is 14,392 since the branch rules moved into references/branches.md,
    # which only a project with create_branch on reads. Its ceiling came down with
    # it, so the room freed is spent deliberately rather than by drift.
    $budget = @{
        'skills/task/SKILL.md'                        = 14600
        'skills/task/references/branches.md'          =  3100
        'skills/next-task/SKILL.md'                   =  2600
        'skills/clean-tasks/SKILL.md'                 =  2600
        'skills/init/SKILL.md'                        =  2300
        'skills/task/references/implementing.md'      =  4500
        'skills/task/references/landing.md'           =  2400
        'skills/task/references/pull-request.md'      =  4800
    }
    foreach ($path in $budget.Keys) {
        $size = (Get-Item (Join-Path $root $path)).Length
        Assert-True ($size -le $budget[$path]) "$path is $size chars, over its $($budget[$path]) budget"
    }

    $whole = (Get-ProtocolFile | ForEach-Object { (Get-Item $_).Length } | Measure-Object -Sum).Sum
    # pull-request.md doubled when the host's review outcome moved into it, and the
    # whole budget moved with it. That weight is paid only by a run that opens or
    # reads a request, which is what a reference file is for. branches.md added its
    # heading and the pointer to it, about 400 chars.
    Assert-True ($whole -le 29000) "the protocol and its reference files are $whole chars, over the 29000 budget"
}

Write-Section 'where the state lives'

function Get-ProtocolSection {
    param([string] $Name, [string] $File = 'skills/task/SKILL.md')

    $body = (Get-Content (Join-Path $root $File) -Raw) -replace "`r`n", "`n"
    $found = [regex]::Match($body, '(?s)\n##\s+' + [regex]::Escape($Name) + '\s*\n(.*?)(?=\n##\s)')
    if (-not $found.Success) { return '' }
    return $found.Groups[1].Value
}

Test-Case 'the protocol states both homes and what picks between them' {
    # Only a branch gives the state a second home, so the table lives in branches.md.
    $section = Get-ProtocolSection 'Where the state lives with a branch' 'skills/task/references/branches.md'
    Assert-True ($section.Length -gt 0) 'branches.md has no Where the state lives with a branch section'
    Assert-True ($section -match 'commit_state_changes') 'the section must name the key that picks between the homes'
    Assert-True ($section -match '(?m)^\|\s*`commit_state_changes: true`\s*\|\s*on\s+`main`') 'the key on must put the state on main'
    Assert-True ($section -match '(?m)^\|\s*`commit_state_changes: false`\s*\|\s*with the work, on the branch') 'the key off must put the state with the work'
    Assert-True ($section -match 'never\s+writes\s+`Tasks\.md`\s+or\s+a\s+task\s+file') 'with the key on the branch must leave the state files alone'
    # The rule protects the two state files, not the directory: a task may change
    # docs/tasks/README.md as work, and this one does.
    Assert-True (-not ($section -match 'never\s+(touches|writes)\s+`docs/tasks/`')) 'the rule must not forbid the whole directory'
}

Test-Case 'the reader rule leaves a reader nothing to guess' {
    # The hole this closed was a tool reading main, finding a stale status and
    # starting the same work twice. A rule that needs guessing reopens it, and so
    # does sending the reader off to compare copies.
    $body = (Get-Content (Join-Path $root 'skills/task/SKILL.md') -Raw) -replace "`r`n", "`n"
    $section = Get-ProtocolSection 'Where the state lives'
    Assert-True ($section -match '`main`\s+is\s+the\s+state') 'the reader rule must start from main'
    Assert-True (-not ($body -match '(?i)most\s+recent\s+wins|whichever\s+is\s+(newer|more\s+recent)')) 'the protocol must not ask a reader to compare two copies'
    Assert-True (-not ($body -match 'git\s+show\s+<branch>')) 'the protocol must not send a reader into another branch-s task file'
}

Test-Case 'the sections that lead to the state rule point at it' {
    foreach ($name in @('Backlog mirror', 'Configuration')) {
        $section = Get-ProtocolSection $name
        Assert-True ($section -match 'Where the state lives') "$name must point at Where the state lives"
    }
    $lazy = Get-ProtocolSection 'Lazy branches' 'skills/task/references/branches.md'
    Assert-True ($lazy -match 'Where the state lives') 'Lazy branches must point at Where the state lives'
    $where = Get-ProtocolSection 'Where the state lives'
    Assert-True ($where -match 'references/branches\.md') 'Where the state lives must point at branches.md for the two homes'
}

Test-Case 'the protocol sends a project with branches to branches.md' {
    # The rules a branch needs are read only on this line's word, so a project with
    # branches on that skipped it would cut branches from the wrong base and keep
    # the state on the wrong branch, with nothing failing.
    $config = Get-ProtocolSection 'Configuration'
    Assert-True ($config -match '(?s)`create_branch`\s+on,\s+read\s+`\$\{CLAUDE_PLUGIN_ROOT\}/skills/task/references/branches\.md`\s+now') 'Configuration must say to read branches.md now when create_branch is on'
}

Write-Section 'the transitions index'

$script:Transitions = @(@('draft', 'planning'), @('planning', 'plan_review'),
                        @('plan_review', 'planned'), @('planned', 'in_progress'),
                        @('in_progress', 'in_review'), @('in_review', 'approved'),
                        @('changes_requested', 'in_review'), @('approved', 'done'),
                        @('any', 'cancelled'))

Test-Case 'the index covers every status and resolves every pointer' {
    # The index is the only thing that says which transitions exist, and a run reads
    # it before it reads anything else. A status it forgets is a status no run can
    # act on; a pointer to a file that is not there leaves the agent with neither
    # the rule nor an error.
    $index = Get-ProtocolSection 'Transitions'
    Assert-True ($index.Length -gt 0) 'the protocol has no Transitions section'

    foreach ($status in @('draft', 'planning', 'plan_review', 'planned',
                          'in_progress', 'in_review', 'changes_requested',
                          'approved', 'done', 'cancelled')) {
        Assert-True ($index -match [regex]::Escape($status)) "the index never names '$status'"
    }
    foreach ($pair in $script:Transitions) {
        $pattern = '(?s)\n\*\*\x60?' + [regex]::Escape($pair[0]) + '.{0,40}' + [regex]::Escape($pair[1])
        Assert-True ($index -match $pattern) "the index has no entry for $($pair[0]) -> $($pair[1])"
    }
    foreach ($named in [regex]::Matches($index, 'references/([a-z-]+\.md)')) {
        $file = $named.Groups[1].Value
        Assert-True (Test-Path (Join-Path $root "skills/task/references/$file")) "the index points at references/$file, which does not exist"
    }
}

Test-Case 'every pointer in the index says to read the file now' {
    # This sentence is the whole reason a reference file is safe. A pointer with no
    # moment at which it is read is a silent failure: the agent that does not follow
    # it gets the rule wrong and nothing fails.
    # Matched across whitespace: the sentence wraps, and the test must not dictate
    # where.
    $index = Get-ProtocolSection 'Transitions'
    foreach ($entry in ($index -split "`n`n")) {
        if (-not ($entry -match 'references/[a-z-]+\.md')) { continue }
        Assert-True ($entry -match 'read\s+that\s+file\s+now') "an index entry names a file without saying to read it now: $($entry.Trim().Substring(0, 50))"
    }
}

Test-Case 'no skill file names an absolute path' {
    # A path from the author's machine resolves nowhere else, and the pointer test
    # above still passes because it reads only the references/ tail. Every pointer
    # goes through ${CLAUDE_PLUGIN_ROOT}.
    foreach ($file in Get-ChildItem (Join-Path $root 'skills') -Recurse -Filter '*.md') {
        $body = Get-Content $file.FullName -Raw
        $hit = [regex]::Match($body, '(?<![A-Za-z])[A-Za-z]:[\\/]|(?<![\w}])/(Users|home)/')
        Assert-True (-not $hit.Success) "$($file.Name) names an absolute path at '$($body.Substring($hit.Index, [Math]::Min(40, $body.Length - $hit.Index)))'"
    }
}

Test-Case 'no transition is written out in two files' {
    # Two copies of a rule is the failure this split could grow: the index keeps a
    # heading for every transition, so a reference file that keeps one too must be
    # the only one, and must be the file the index sends the agent to.
    $index = Get-ProtocolSection 'Transitions'
    foreach ($pair in $script:Transitions) {
        $heading = '(?m)^\*\*\x60?' + [regex]::Escape($pair[0]) + '.{0,40}' + [regex]::Escape($pair[1])
        $holders = @(Get-ChildItem (Join-Path $root 'skills/task/references') -Filter '*.md' |
            Where-Object { ((Get-Content $_.FullName -Raw) -replace "`r`n", "`n") -match $heading } |
            ForEach-Object { $_.Name })
        Assert-True ($holders.Count -le 1) "$($pair[0]) -> $($pair[1]) is written out in $($holders -join ' and ')"

        $entry = [regex]::Match($index, '(?s)\n\*\*\x60?' + [regex]::Escape($pair[0]) + '.{0,40}' +
                                        [regex]::Escape($pair[1]) + '(.*?)(?=\n\*\*\x60|\n\*\*any|\z)').Value
        if ($entry -match 'references/([a-z-]+\.md)') {
            $named = $matches[1]
            if ($holders.Count -eq 1) {
                Assert-Equal $named $holders[0] "the index sends $($pair[0]) -> $($pair[1]) to a file that does not hold it"
            }
            else {
                # A human-only gate keeps its whole rule in the index and still sends
                # the agent on for the cleanup that follows it, as `cancelled` does.
                # The file then holds work rather than the transition, so it is asked
                # only to be about that status.
                $text = (Get-Content (Join-Path $root "skills/task/references/$named") -Raw) -replace "`r`n", "`n"
                Assert-True ($text -match [regex]::Escape($pair[1])) "the index sends $($pair[0]) -> $($pair[1]) to references/$named, which says nothing about it"
            }
        }
        else {
            Assert-Equal 0 $holders.Count "$($pair[0]) -> $($pair[1]) sits in a reference file the index does not name"
        }
    }
}

Test-Case 'the human-facing files say the key decides a home too' {
    # Several files tell the configuration story and only this suite keeps them in
    # step.
    $expected = @{
        'README.md'                      = 'where\*\*\s+the\s+bookkeeping\s+lives'
        'docs/tasks/README.md'           = 'where\*\*\s+the\s+bookkeeping\s+lives'
        'skills/init/templates/Tasks.md' = 'where\s+the\s+task\s+file\s+and\s+these\s+brackets\s+live'
    }
    foreach ($path in $expected.Keys) {
        $text = (Get-Content (Join-Path $root $path) -Raw) -replace "`r`n", "`n"
        Assert-True ($text -match $expected[$path]) "$path must say the key also decides where the state lives"
    }
}

Test-Case 'the use cases behind the rule are written down' {
    # The protocol holds the rule; this file holds why the keys are set the way
    # they are, and nothing else keeps it in step.
    $text = (Get-Content (Join-Path $root 'docs/UseCases.md') -Raw) -replace "`r`n", "`n"
    Assert-True ($text -match 'Where the state lives') 'docs/UseCases.md must name the protocol section holding the rule'
    foreach ($case in @('A\.', 'B\.', 'C\.')) {
        Assert-True ($text -match ('(?m)^##\s+' + $case)) "docs/UseCases.md lost case $($case -replace '\\', '')"
    }
    Assert-True ($text -match 'clean\s+tree') 'docs/UseCases.md must keep the clean-tree argument for the key on'
}

Test-Case 'configuration is read from the frontmatter over the defaults' {
    $cases = @(
        @{ Name = 'no frontmatter';  Text = "# Task Backlog`n`ntext";                       Branch = $true;  Pr = $false; Squash = $true;  State = $true },
        @{ Name = 'branch off';      Text = "---`ncreate_branch: false`n---`n# Backlog";    Branch = $false; Pr = $false; Squash = $true;  State = $true },
        @{ Name = 'request on';      Text = "---`ncreate_pull_request: true`n---`n";        Branch = $true;  Pr = $true;  Squash = $true;  State = $true },
        @{ Name = 'squash off';      Text = "---`nsquash_on_merge: false`n---`n# Backlog";  Branch = $true;  Pr = $false; Squash = $false; State = $true },
        @{ Name = 'state off';       Text = "---`ncommit_state_changes: false`n---`n";      Branch = $true;  Pr = $false; Squash = $true;  State = $false },
        @{ Name = 'both set';        Text = "---`ncreate_branch: false`ncreate_pull_request: true`n---`n"; Branch = $false; Pr = $true; Squash = $true; State = $true },
        @{ Name = 'all five set';    Text = "---`ncreate_branch: true`ncreate_pull_request: false`nsquash_on_merge: false`ncommit_state_changes: false`npull_request_url: https://gitlab.com/acme/widgets`n---`n"; Branch = $true; Pr = $false; Squash = $false; State = $false; Url = 'https://gitlab.com/acme/widgets' },
        @{ Name = 'unknown key';     Text = "---`nwhatever: 3`n---`n";                      Branch = $true;  Pr = $false; Squash = $true;  State = $true },
        @{ Name = 'not at the top';  Text = "# Backlog`n`n---`nsquash_on_merge: false`n---`n"; Branch = $true; Pr = $false; Squash = $true; State = $true },
        @{ Name = 'a host url';      Text = "---`npull_request_url: https://github.com/acme/widgets`n---`n"; Branch = $true; Pr = $false; Squash = $true; State = $true; Url = 'https://github.com/acme/widgets' },
        @{ Name = 'a url with no value'; Text = "---`npull_request_url:`n---`n";             Branch = $true;  Pr = $false; Squash = $true;  State = $true }
    )
    foreach ($case in $cases) {
        $config = Get-TaskConfig $case.Text
        Assert-Equal $case.Branch $config['create_branch'] "create_branch with $($case.Name)"
        Assert-Equal $case.Pr $config['create_pull_request'] "create_pull_request with $($case.Name)"
        Assert-Equal $case.Squash $config['squash_on_merge'] "squash_on_merge with $($case.Name)"
        Assert-Equal $case.State $config['commit_state_changes'] "commit_state_changes with $($case.Name)"

        # A case that says nothing about the URL expects the default, which is empty.
        $url = if ($case.ContainsKey('Url')) { $case.Url } else { '' }
        Assert-Equal $url $config['pull_request_url'] "pull_request_url with $($case.Name)"
    }
}

Test-Case 'a value that is not a boolean is rejected' {
    foreach ($text in @("---`ncreate_branch: yes`n---`n",
                        "---`ncreate_pull_request: https://github.com/acme/widgets`n---`n")) {
        $rejected = $false
        try { Get-TaskConfig $text } catch { $rejected = $true }
        Assert-True $rejected "a boolean key must reject the value in: $text"
    }
}

Test-Case 'the string key is carried through, not parsed as a boolean' {
    # pull_request_url is the one key whose value is neither true nor false, so the
    # boolean rule must not reach it. It is carried verbatim, including a value that
    # the protocol will go on to refuse as a host it cannot drive.
    foreach ($url in @('https://github.com/acme/widgets',
                       'https://bitbucket.org/acme/widgets',
                       'https://github.example.com/acme/widgets')) {
        $config = Get-TaskConfig "---`npull_request_url: $url`n---`n"
        Assert-Equal $url $config['pull_request_url'] "pull_request_url carries $url"
    }
}

Test-Case 'the protocol states the string key, its refusal and the hosts it drives' {
    $skill = (Get-Content (Join-Path $root 'skills/task/SKILL.md') -Raw) -replace "`r`n", "`n"
    $body = Get-ProtocolText
    $host_md = (Get-Content (Join-Path $root 'skills/task/references/pull-request.md') -Raw) -replace "`r`n", "`n"

    Assert-True ($skill -match 'pull_request_url') 'the protocol must name pull_request_url'
    Assert-True ($skill -match 'Four are booleans') 'the protocol must say that not every key is a boolean'
    # The prose wraps, so every multi-word match here tolerates a line break. The
    # window is what stops the key and its refusal drifting into different files.
    Assert-True ($body -match '(?s)pull_request_url.{0,300}refused\s+by\s+name') 'the protocol must say an undrivable host is refused by name'

    Assert-True ($host_md -match 'pull_request_url') 'the host reference must resolve the host from the key'
    Assert-True ($host_md -match 'git remote get-url origin') 'the host reference must keep the origin fallback'
    Assert-True ($host_md -match '(?s)refused\s+by\s+name.{0,500}in_progress') 'the host reference must leave a refused task at in_progress'
    foreach ($driveable in @('github\.com', 'gitlab\.com')) {
        Assert-True ($host_md -match $driveable) "the host reference must name $($driveable -replace '\\', '') as drivable"
    }
}

Test-Case 'this project states its own configuration' {
    $text = Get-Content (Join-Path $root 'docs/tasks/Tasks.md') -Raw
    Assert-True ($text.TrimStart() -match '^---') 'docs/tasks/Tasks.md must open with the configuration frontmatter'

    $config = Get-TaskConfig $text
    foreach ($key in @('create_branch', 'create_pull_request', 'squash_on_merge',
                       'commit_state_changes')) {
        Assert-True ($config[$key] -is [bool]) "$key must be a boolean"
    }
    Assert-True ($config['pull_request_url'] -is [string]) 'pull_request_url must be a string'
}

Write-Section 'the init skill'

function Get-TemplatePath {
    param([string] $Name)

    return (Join-Path $root "skills/init/templates/$Name")
}

Test-Case 'both templates exist' {
    foreach ($name in @('Tasks.md', 'README.md')) {
        Assert-True (Test-Path (Get-TemplatePath $name)) "skills/init/templates/$name is missing"
    }
}

Test-Case 'the backlog template is a valid backlog' {
    $text = Get-Content (Get-TemplatePath 'Tasks.md') -Raw
    Assert-True ($text.TrimStart() -match '^---') 'the template must open with the configuration frontmatter'

    $config = Get-TaskConfig $text
    Assert-Equal $true $config['create_branch'] 'the template default for create_branch'
    Assert-Equal $false $config['create_pull_request'] 'the template default for create_pull_request'
    Assert-Equal $true $config['squash_on_merge'] 'the template default for squash_on_merge'
    Assert-Equal $true $config['commit_state_changes'] 'the template default for commit_state_changes'

    # pull_request_url is deliberately absent from the template's frontmatter: it is
    # empty by default, and an empty fifth line in every new backlog is noise. The
    # paragraph under the frontmatter still has to say the key exists.
    Assert-Equal '' $config['pull_request_url'] 'the template must leave pull_request_url unset'
    Assert-True ($text -match 'pull_request_url') 'the template must still name pull_request_url'

    foreach ($status in @('draft', 'planning', 'plan_review', 'planned',
                          'in_progress', 'in_review', 'changes_requested',
                          'approved', 'done', 'cancelled')) {
        Assert-True ($text -match [regex]::Escape($status)) "the template must name the status '$status'"
    }
    foreach ($priority in @('high', 'medium', 'low')) {
        Assert-True ($text -match [regex]::Escape($priority)) "the template must name the priority '$priority'"
    }

    Assert-True ($text -match '(?m)^##\s+Backlog\s*$') 'the template must have a Backlog heading'
    $after = ($text -split '(?m)^##\s+Backlog\s*$')[1]
    Assert-True (-not ($after -match '(?m)^###\s')) 'the template must hold no backlog entry'
}

Test-Case 'the template and this project do not drift' {
    $template = Get-Content (Get-TemplatePath 'Tasks.md') -Raw
    $mine = Get-Content (Join-Path $root 'docs/tasks/Tasks.md') -Raw

    foreach ($shared in @('draft', 'planning', 'plan_review', 'planned',
                          'in_progress', 'in_review', 'changes_requested',
                          'approved', 'done', 'cancelled',
                          'create_branch', 'create_pull_request')) {
        Assert-True ($template -match [regex]::Escape($shared)) "the template is missing '$shared'"
    }
    foreach ($key in @('create_branch', 'create_pull_request')) {
        Assert-True ($mine -match [regex]::Escape($key)) "this project's Tasks.md is missing '$key'"
    }

    # The template states the statuses because a new project's backlog is the only
    # thing its reader has. This project has the plugin installed, so its own
    # Tasks.md points at the protocol instead of repeating it. Drift here is the
    # preamble growing its own copy of the statuses back; the brackets on the
    # entries are the mirror, and another case checks those.
    Assert-True ($mine -match [regex]::Escape('skills/task/SKILL.md')) "this project's Tasks.md must point at the protocol for the statuses"

    $restated = @()
    $mineLines = $mine -split "`r?`n"
    for ($i = 0; $i -lt $mineLines.Count; $i++) {
        if ($mineLines[$i] -match '^##\s+Backlog') { break }
        foreach ($status in @('draft', 'planning', 'plan_review', 'planned',
                              'in_progress', 'in_review', 'changes_requested',
                              'approved', 'cancelled')) {
            if ($mineLines[$i] -match [regex]::Escape($status)) { $restated += "line $($i + 1): $status" }
        }
    }
    Assert-True ($restated.Count -eq 0) "this project's Tasks.md restates the statuses instead of pointing at them ($($restated -join '; '))"

    # The template states every key; a project need not. An omitted key falls back
    # to the human's own answer and then to the default, so leaving out one that
    # decides nothing here - squash_on_merge with create_branch: false - is a legal
    # state, not drift. What would be drift is a key the template never names.
    Assert-True ($template -match 'squash_on_merge') 'the template is missing squash_on_merge'
    Assert-True ($template -match 'commit_state_changes') 'the template is missing commit_state_changes'

    $lines = ($mine -split "`r?`n")
    Assert-Equal '---' $lines[0].Trim() "this project's Tasks.md must open with the frontmatter"
    for ($i = 1; $i -lt $lines.Count -and $lines[$i].Trim() -ne '---'; $i++) {
        if ($lines[$i] -match '^([A-Za-z0-9_-]+):') {
            Assert-True ($template -match [regex]::Escape($matches[1])) "this project states '$($matches[1])', which the template never names"
        }
    }
    foreach ($text in @($template, $mine)) {
        Assert-True ($text -match '(?m)^##\s+Backlog\s*$') 'both must have a Backlog heading'
        Assert-True ($text -match 'Priorities') 'both must state the priorities'
    }
}

Test-Case 'the README template points at the plugin, not at itself' {
    $text = Get-Content (Get-TemplatePath 'README.md') -Raw
    foreach ($rule in @('task', '/task:task', '/task:next-task', 'Tasks.md')) {
        Assert-True ($text -match [regex]::Escape($rule)) "the README template must mention '$rule'"
    }
    Assert-True (-not ($text -match 'AGENTS\.md')) 'the README template must not mention AGENTS.md'
}

Test-Case 'the init skill states its two guards' {
    $body = Get-Content (Join-Path $root 'skills/init/SKILL.md') -Raw
    Assert-True ($body -match 'templates') 'the skill must copy the templates'
    Assert-True ($body -match 'overwrite|change nothing|already exists') 'the skill must refuse to overwrite an existing Tasks.md'
    Assert-True ($body -match 'task file') 'the skill must say it writes no task file'
}

Test-Case 'the plugin advertises four skills' {
    $readme = Get-Content (Join-Path $root 'README.md') -Raw
    Assert-True ($readme -match [regex]::Escape('/task:init')) 'README.md must list /task:init'

    $marketplace = Get-JsonFile '.claude-plugin/marketplace.json'
    Assert-True (-not ($marketplace.plugins[0].description -match 'three skills')) 'the marketplace entry still says three skills'
}

Test-Case 'the protocol makes branch: conditional when it creates a task' {
    $body = Get-Content (Join-Path $root 'skills/task/SKILL.md') -Raw
    $step = [regex]::Match($body, '(?s)\d\. Write `docs/tasks/<slug>\.md`.*?\n\d\. ').Value
    Assert-True ($step.Length -gt 0) 'the Creating a task step that writes the file was not found'
    Assert-True ($step -match 'create_branch') 'that step must make branch: conditional on create_branch'
}


Test-Case 'the implementation transition owns the documentation' {
    # The block runs from the planned heading to the next transition heading, in
    # whichever file holds it, and the phrases are matched across whitespace: the
    # test must not dictate where the prose wraps, nor how many paragraphs a
    # transition takes.
    $step = Get-Transition 'planned' 'in_progress'
    Assert-True ($step.Length -gt 0) 'the planned to in_progress transition was not found'
    Assert-True ($step -match 'documentation') 'that transition must say the implementation updates the documentation'

    $clean = Get-Content (Join-Path $root 'skills/clean-tasks/SKILL.md') -Raw
    Assert-True ($clean -match 'not\s+this\s+skill') 'clean-tasks must say keeping documentation correct is not its job'
    Assert-True ($clean -match 'never\s+as\s+part\s+of\s+reaching') 'clean-tasks must keep its never-on-your-own guard'
}
Test-Case 'the review handover is part of reaching in_review' {
    # Each block runs to the next transition heading, which starts with a backtick;
    # bold text inside the prose does not. Phrases are matched across whitespace:
    # the test must not dictate where the prose wraps.
    $step = Get-Transition 'in_progress' 'in_review'
    Assert-True ($step.Length -gt 0) 'the in_progress to in_review transition was not found'
    Assert-True ($step -match '##\s+How\s+to\s+review') 'that transition must name the How to review section'
    Assert-True ($step -match 'not\s+run') 'that transition must require a step that was not run to say so'
    Assert-True ($step -match 'restate') 'that transition must cap the section, not restating the plan or the Result'

    $appr = Get-Transition 'in_review' 'approved'
    Assert-True ($appr.Length -gt 0) 'the in_review to approved transition was not found'
    Assert-True ($appr -match 'How\s+to\s+review') 'that transition must point the human at the section'
    Assert-True ($appr -match 'approved.{0,40}signal|signal') 'that transition must say approved is the whole signal'
}

Test-Case 'a How to review section is never an empty heading' {
    foreach ($file in Get-TaskFiles) {
        $text = ([System.IO.File]::ReadAllText($file.FullName, (New-Object System.Text.UTF8Encoding($false)))) -replace "`r`n", "`n"
        $m = [regex]::Match($text, '(?s)\n##\s+How to review\s*\n(.*?)(?=\n#|\z)')
        if (-not $m.Success) { continue }
        Assert-True ($m.Groups[1].Value.Trim().Length -gt 0) "$($file.Name) has a How to review heading with nothing under it"
    }
}
Write-Section 'kinds and the heading prefix'

$script:TaskKinds = @('feature', 'bug', 'task')

function Split-TaskHeading {
    param([string] $Heading)

    # Accepts a whole backlog heading or a bare title: the leading hashes and the
    # trailing brackets are dropped before the prefix is looked for.
    $text = (($Heading.Trim() -replace '^#+\s*', '') -replace '\s*\[[^\]]*\]\s*$', '').Trim()

    if ($text -match '^([A-Za-z]+):\s*(\S.*)$') {
        $word = $matches[1].ToLowerInvariant()
        if ($script:TaskKinds -contains $word) {
            return @{ Kind = $word; Title = $matches[2].Trim() }
        }
    }
    return @{ Kind = 'task'; Title = $text }
}

function Get-EntryBrackets {
    param([string] $Heading)

    if (-not ($Heading -match '\[([^\]]*)\]\s*$')) { throw "no brackets in '$Heading'" }
    $fields = @(($matches[1] -split ',') | ForEach-Object { $_.Trim() })
    if ($fields.Count -ne 2) {
        throw "the brackets hold exactly two fields, got $($fields.Count) in '$Heading'"
    }
    return @{ Status = $fields[0]; Priority = $fields[1] }
}

function Get-BacklogHeadings {
    $inBacklog = $false
    $found = @()
    foreach ($line in (Get-Content (Join-Path $root 'docs/tasks/Tasks.md'))) {
        if ($line -match '^##\s+Backlog') { $inBacklog = $true; continue }
        if ($inBacklog -and $line -match '^###\s+(.+)$') { $found += $matches[1] }
    }
    return $found
}

Test-Case 'a heading prefix names the kind, and its absence means task' {
    $cases = @(
        @{ Heading = 'feature: add a login page';     Kind = 'feature'; Title = 'add a login page' },
        @{ Heading = 'bug: duplicate invoice rows';   Kind = 'bug';     Title = 'duplicate invoice rows' },
        @{ Heading = 'task: bump the plugin version'; Kind = 'task';    Title = 'bump the plugin version' },
        @{ Heading = 'Feature: Add A Login Page';     Kind = 'feature'; Title = 'Add A Login Page' },
        @{ Heading = '### bug: rows [draft, high]';   Kind = 'bug';     Title = 'rows' },
        @{ Heading = 'bump the plugin version';       Kind = 'task';    Title = 'bump the plugin version' }
    )
    foreach ($case in $cases) {
        $parsed = Split-TaskHeading $case.Heading
        Assert-Equal $case.Kind $parsed.Kind "kind of '$($case.Heading)'"
        Assert-Equal $case.Title $parsed.Title "title of '$($case.Heading)'"
    }
}

Test-Case 'the slug comes from the title, never from the prefix' {
    $parsed = Split-TaskHeading 'feature: add a login page'
    $slug = Get-TaskSlug $parsed.Title
    Assert-Equal 'add-a-login-page' $slug 'the prefix must be stripped before the slug is derived'
    Assert-Equal 'feature/add-a-login-page' "$($parsed.Kind)/$slug" 'the branch must not carry the kind twice'
    Assert-True (Test-TaskSlug $slug) 'the stripped slug must still pass the rule'
}

Test-Case 'a colon after anything but a kind is part of the title' {
    # hotfix is the one that matters: it was named in the backlog entry and is
    # deliberately not a kind, so it must read as an ordinary title.
    foreach ($case in @(
        @{ Heading = 'fix: parser crash';    Title = 'fix: parser crash';    Slug = 'fix-parser-crash' },
        @{ Heading = 'hotfix: token expiry'; Title = 'hotfix: token expiry'; Slug = 'hotfix-token-expiry' },
        @{ Heading = 'chore: bump';          Title = 'chore: bump';          Slug = 'chore-bump' }
    )) {
        $parsed = Split-TaskHeading $case.Heading
        Assert-Equal 'task' $parsed.Kind "'$($case.Heading)' is a task, not a fourth kind"
        Assert-Equal $case.Title $parsed.Title "title of '$($case.Heading)'"
        Assert-Equal $case.Slug (Get-TaskSlug $parsed.Title) "slug of '$($case.Heading)'"
    }
}

Test-Case 'a task file with no kind: key is a task' {
    foreach ($file in (Get-TaskFiles)) {
        $fm = Get-Frontmatter $file.FullName
        $kind = $fm['kind']
        if ([string]::IsNullOrWhiteSpace($kind)) { $kind = 'task' }
        Assert-True ($script:TaskKinds -contains $kind) "$($file.Name) has an unknown kind '$kind'"
    }
}

Test-Case 'the protocol names the three kinds and what each branch is called' {
    $body = Get-Content (Join-Path $root 'skills/task/SKILL.md') -Raw
    Assert-True ($body -match [regex]::Escape('`<kind>/<slug>`')) 'the protocol must say a branch is called <kind>/<slug>'
    Assert-True ($body -match [regex]::Escape("kind: $($script:TaskKinds -join ' | ')")) 'the frontmatter must name the three kinds'
    Assert-True ($body -match 'no\s+prefix\s+means') 'the protocol must state the default kind'
    Assert-True ($body -match 'stripped') 'the protocol must say the prefix is stripped before the slug'
    Assert-True (-not ($body -match 'hotfix/<slug>')) 'hotfix is not a kind and has no branch of its own'
}

Test-Case 'every branch name is its kind and its id' {
    foreach ($file in (Get-TaskFiles)) {
        $fm = Get-Frontmatter $file.FullName
        $branch = $fm['branch']
        if ([string]::IsNullOrWhiteSpace($branch)) { continue }
        $kind = $fm['kind']
        if ([string]::IsNullOrWhiteSpace($kind)) { $kind = 'task' }
        Assert-Equal "$kind/$($fm['id'])" $branch "$($file.Name): branch must be <kind>/<id>"
    }
    # Stated for all three kinds as well, so the rule is still tested in a project
    # like this one, where create_branch is off and no task file carries a branch.
    foreach ($kind in $script:TaskKinds) {
        $parsed = Split-TaskHeading "${kind}: add a login page"
        Assert-Equal "$kind/add-a-login-page" "$($parsed.Kind)/$(Get-TaskSlug $parsed.Title)" "derived branch for $kind"
    }
}

if ($git) {
    Test-Case 'a branch name for every kind is a legal git ref' {
        foreach ($kind in $script:TaskKinds) {
            $null = & $git.Source check-ref-format "refs/heads/$kind/add-a-login-page"
            if ($LASTEXITCODE -ne 0) { throw "$kind/add-a-login-page is not a legal branch name" }
        }
    }
}
else {
    Skip-Case 'a branch name for every kind is a legal git ref' 'git is not on PATH'
}

Test-Case 'the brackets hold exactly two fields' {
    $headings = Get-BacklogHeadings
    Assert-True ($headings.Count -gt 0) 'docs/tasks/Tasks.md holds no backlog entries'
    foreach ($heading in $headings) {
        $brackets = Get-EntryBrackets $heading
        Assert-True (-not [string]::IsNullOrWhiteSpace($brackets.Status)) "'$heading' has no status"
        Assert-True (-not [string]::IsNullOrWhiteSpace($brackets.Priority)) "'$heading' has no priority"
    }
    $rejected = $false
    try { Get-EntryBrackets '### add a login page [draft, high, feature]' } catch { $rejected = $true }
    Assert-True $rejected 'a third bracket field must be rejected: the kind lives in the heading'
}

Test-Case 'a heading prefix matches its task file kind' {
    foreach ($heading in (Get-BacklogHeadings)) {
        $parsed = Split-TaskHeading $heading
        $path = Join-Path $root "docs/tasks/$(Get-TaskSlug $parsed.Title).md"
        if (-not (Test-Path $path)) { continue }
        $fm = Get-Frontmatter $path
        $kind = $fm['kind']
        if ([string]::IsNullOrWhiteSpace($kind)) { $kind = 'task' }
        Assert-Equal $parsed.Kind $kind "$(Split-Path -Leaf $path): kind must mirror the heading prefix"
    }
}

Write-Section 'the status decides whether a plan is required'

Test-Case 'the protocol states both routes out of draft, and both are human only' {
    $body = (Get-Content (Join-Path $root 'skills/task/SKILL.md') -Raw) -replace "`r`n", "`n"
    $step = [regex]::Match($body, '(?s)\n\*\*\x60draft(.*?)(?=\n\*\*\x60planning)').Value
    Assert-True ($step.Length -gt 0) 'the draft transition was not found'
    Assert-True ($step -match 'planning') 'draft must offer the planning route'
    Assert-True ($step -match 'planned') 'draft must offer the straight-to-planned route'
    Assert-True ($step -match 'human\s+only') 'both routes out of draft are human only'
}

Test-Case 'the protocol says planned without a plan means implement it' {
    $body = Get-ProtocolText
    $step = Get-Transition 'planned' 'in_progress'
    Assert-True ($step.Length -gt 0) 'the planned to in_progress transition was not found'
    Assert-True ($step -match 'Implementation\s+Plan') 'that transition must name the section whose absence waives planning'
    Assert-True ($body -match 'reject') 'the protocol must say how a human rejects a plan'
    Assert-True ($body -match 'no\s+kind\s+skips') 'the protocol must say no kind skips human review'
    # No test asserts that a planned task has a plan section. That invariant is
    # deliberately gone: planned means cleared to implement, with or without one.
}

Test-Case 'a plan waits for a human at plan_review' {
    # planning -> planned was the AI clearing its own plan: the next run read
    # planned as "one a human verified" and implemented a plan nobody had seen.
    $body = (Get-Content (Join-Path $root 'skills/task/SKILL.md') -Raw) -replace "`r`n", "`n"
    Assert-True ($body -match '(?m)^\*\*\x60planning\x60.{0,12}\x60plan_review\x60\*\*') 'planning must end at plan_review'
    Assert-True (-not ($body -match '(?m)^\*\*\x60planning\x60.{0,12}\x60planned\x60\*\*')) 'the old planning to planned transition must be gone'

    $step = [regex]::Match($body, '(?s)\n\*\*\x60plan_review\x60(.*?)(?=\n\*\*\x60)').Value
    Assert-True ($step.Length -gt 0) 'the plan_review transition was not found'
    Assert-True ($step -match 'human only') 'plan_review must be a human-only gate'
    Assert-True ($step -match '\x60planning\x60') 'plan_review must offer the route back to planning'
}

Test-Case 'the agent never sets planned' {
    # The whole point of the new status: planned is a human clearance, so no
    # AI-set status is also a clearance to implement.
    $step = Get-Transition 'planned' 'in_progress'
    Assert-True ($step.Length -gt 0) 'the planned to in_progress transition was not found'
    Assert-True ($step -match 'only\s+ever\s+set\s+by\s+a\s+human') 'planned -> in_progress must say planned is human-set'
}

Test-Case 'the human-facing files name the plan review gate' {
    foreach ($path in @('README.md', 'docs/tasks/README.md',
                        'skills/init/templates/Tasks.md', 'skills/next-task/SKILL.md')) {
        $text = (Get-Content (Join-Path $root $path) -Raw) -replace "`r`n", "`n"
        Assert-True ($text -match 'plan_review') "$path must name plan_review"
    }
}

Test-Case 'the branch is created only when there is something to commit' {
    $body = Get-ProtocolText
    Assert-True ($body -match 'something\s+to\s+commit') 'the protocol must create the branch lazily'
    Assert-True ($body -match 'does\s+not\s+assert') 'branch: must name the branch without asserting it exists'
}

Test-Case 'the entry link is named file:, not plan:' {
    $task = Get-Content (Join-Path $root 'skills/task/SKILL.md') -Raw
    Assert-True ($task -match [regex]::Escape('file: [<slug>.md](<slug>.md)')) 'the protocol must write a file: link'

    foreach ($name in @('task', 'next-task', 'clean-tasks')) {
        $body = Get-Content (Join-Path $root "skills/$name/SKILL.md") -Raw
        Assert-True (-not ($body -match 'plan:')) "skills/$name/SKILL.md still names the entry link plan:"
        Assert-True ($body -match 'file:') "skills/$name/SKILL.md must name the entry link file:"
    }

    foreach ($path in @('docs/tasks/Tasks.md', 'skills/init/templates/Tasks.md', 'docs/tasks/README.md')) {
        $text = Get-Content (Join-Path $root $path) -Raw
        Assert-True (-not ($text -match 'plan:')) "$path still carries a plan: line"
    }
}

Test-Case 'the backlog template documents the kinds and the plan-skipping route' {
    $text = Get-Content (Get-TemplatePath 'Tasks.md') -Raw
    foreach ($kind in $script:TaskKinds) {
        Assert-True ($text -match [regex]::Escape("${kind}:")) "the template must name the kind '$kind'"
    }
    Assert-True ($text -match 'file:') 'the template must name the file: link'
    Assert-True ($text -match 'no\s+prefix') 'the template must state the default kind'
    Assert-True ($text -match 'with\s+no\s+plan') 'the template must say planned with no plan means implement it'
}
Write-Section 'the GitHub build'

$script:WorkflowPath = '.github/workflows/build.yml'

Test-Case 'a workflow runs the unit tests on a Windows runner' {
    $path = Join-Path $root $script:WorkflowPath
    Assert-True (Test-Path $path) "$script:WorkflowPath is missing"
    $text = (Get-Content $path -Raw) -replace "`r`n", "`n"

    Assert-True ($text -match '(?m)^on:') 'the workflow must state its triggers'
    Assert-True ($text -match 'push') 'the workflow must run on push'
    Assert-True ($text -match 'pull_request') 'the workflow must run on pull requests'
    Assert-True ($text -match 'actions/checkout@v\d+') 'the workflow must check the repository out'
    Assert-True ($text -match [regex]::Escape('tests/Test-Plugin.ps1')) 'the workflow must run the test script'
}

Test-Case 'the suite is never run on a runner that cannot run it' {
    # Test-Plugin.ps1 is Windows PowerShell: here-strings, powershell.exe, CRLF.
    $text = (Get-Content (Join-Path $root $script:WorkflowPath) -Raw) -replace "`r`n", "`n"
    Assert-True ($text -match 'runs-on:\s*windows-') 'the job must run on a Windows runner'
    Assert-True (-not ($text -match 'ubuntu|macos')) 'no job may run the suite on a non-Windows runner'
    Assert-True ($text -match 'powershell') 'the workflow must invoke Windows PowerShell by name'
}

Test-Case 'the workflow needs nothing the runner does not have' {
    # The suite skips the validate case when the claude CLI is absent, so the
    # workflow must not depend on it: installing and authenticating that CLI is
    # its own task, not part of a build. A comment may name it; a step may not,
    # so the comments are dropped before looking.
    $lines = @((Get-Content (Join-Path $root $script:WorkflowPath)) |
        Where-Object { $_ -notmatch '^\s*#' })
    $live = $lines -join "`n"
    Assert-True (-not ($live -match 'claude')) 'no step may invoke the claude CLI'
    Assert-True (-not ($live -match 'npm|pip|choco')) 'the workflow must install nothing to run the suite'
}

Test-Case 'the README says the tests also run in CI' {
    $readme = Get-Content (Join-Path $root 'README.md') -Raw
    Assert-True ($readme -match [regex]::Escape('tests/Test-Plugin.ps1')) 'README.md must document the test command'
    Assert-True ($readme -match [regex]::Escape($script:WorkflowPath)) "README.md must name $script:WorkflowPath"
}
Write-Section 'the repository tells an agent where things are'

$script:ClaudeMdPath = 'CLAUDE.md'

Test-Case 'a root CLAUDE.md names the test command and the source of truth' {
    $path = Join-Path $root $script:ClaudeMdPath
    Assert-True (Test-Path $path) 'CLAUDE.md is missing from the repository root'
    $text = (Get-Content $path -Raw) -replace "`r`n", "`n"

    Assert-True ($text -match 'Test-Plugin\.ps1') 'CLAUDE.md must name the test command'
    Assert-True ($text -match '-Detailed') 'CLAUDE.md must name the switch that prints every case'
    Assert-True ($text -match [regex]::Escape('skills/task/SKILL.md')) 'CLAUDE.md must point at the protocol as the single source of truth'
    Assert-True ($text -match [regex]::Escape('.claude-plugin/plugin.json')) 'CLAUDE.md must name where the version is bumped'
}

Test-Case 'CLAUDE.md says where things are, not what the rules are' {
    # The audit that produced this file found the protocol restated in five
    # places. CLAUDE.md must not become a sixth: it names files, never statuses.
    $text = Get-Content (Join-Path $root $script:ClaudeMdPath) -Raw
    $statuses = @('draft', 'planning', 'plan_review', 'planned', 'in_progress',
                  'in_review', 'changes_requested', 'approved', 'cancelled')
    $named = @($statuses | Where-Object { $text -match [regex]::Escape($_) })
    Assert-True ($named.Count -eq 0) "CLAUDE.md states the status $($named -join ', '), which skills/task/SKILL.md owns alone"
}

Test-Case 'the suite is quiet unless asked, and writes to the output stream' {
    $text = (Get-Content (Join-Path $root 'tests/Test-Plugin.ps1') -Raw) -replace "`r`n", "`n"
    # Assembled, because the literal would otherwise be in the file it forbids.
    $host_write = 'Write' + '-Host'

    Assert-True ($text -match [regex]::Escape('param([switch] $Detailed)')) 'the suite must take a -Detailed switch'
    Assert-True (-not ($text -match $host_write)) 'the suite must write to the output stream, so that a caller can filter it'
    Assert-True ($text -match [regex]::Escape('Write-Output "passed')) 'the totals line must print whether or not -Detailed was passed'

    $readme = Get-Content (Join-Path $root 'README.md') -Raw
    Assert-True ($readme -match '-Detailed') 'README.md must document the switch'
}

Write-Section 'claude plugin validate'

$claude = Get-Command claude -ErrorAction SilentlyContinue
if ($claude) {
    Test-Case 'claude plugin validate passes' {
        $output = & $claude.Source plugin validate $root
        if ($LASTEXITCODE -ne 0) { throw ($output -join "`n") }
    }
}
else {
    Skip-Case 'claude plugin validate passes' 'claude is not on PATH'
}

Write-Output ''
Write-Output "passed $script:Passed, failed $script:Failed, skipped $script:Skipped"

if ($script:Failed -gt 0) { exit 1 }
exit 0
