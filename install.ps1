# Keeps AI tools off the GitHub contributor list. Needs git; the GitHub half also needs gh.
param(
    [Parameter(Position = 0)]
    [string]$Command = ""
)

$ErrorActionPreference = "Stop"

$RepoSlug = if ($env:NO_AI_COAUTHOR_REPO) { $env:NO_AI_COAUTHOR_REPO } else { "chunnylab/no-ai-coauthor" }
$RepoRef  = if ($env:NO_AI_COAUTHOR_REF)  { $env:NO_AI_COAUTHOR_REF }  else { "v1.0.0" }
$RawBase  = "https://raw.githubusercontent.com/$RepoSlug/$RepoRef"

$Here = $PSScriptRoot
$LocalMode = ($Here -and (Test-Path (Join-Path $Here "hooks\commit-msg")))

if (-not $Command) {
    $Command = if ($LocalMode) { "help" } else { "hooks" }
}

$ConfigBase = if ($env:XDG_CONFIG_HOME) { $env:XDG_CONFIG_HOME } else { Join-Path $HOME ".config" }
$HooksDir = Join-Path $ConfigBase "git\hooks"
$HooksDirGit = $HooksDir -replace "\\", "/"
$RulesetName = "no-ai-attribution"

function Require-Command([string]$Name) {
    if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
        throw "missing required command: $Name"
    }
}

function Write-UnixFile([string]$Content, [string]$Dest) {
    $Normalized = $Content -replace "`r`n", "`n"
    $Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Dest, $Normalized, $Utf8NoBom)
}

function Fetch-File([string]$RelPath, [string]$Dest) {
    if ($LocalMode) {
        $Src = Join-Path $Here ($RelPath -replace "/", "\")
        if (Test-Path $Src) {
            $Content = [System.IO.File]::ReadAllText($Src)
            Write-UnixFile $Content $Dest
            return
        }
    }
    $Url = "$RawBase/$RelPath"
    $Response = Invoke-WebRequest -Uri $Url -UseBasicParsing
    $RawContent = if ($Response.Content -is [byte[]]) {
        [System.Text.Encoding]::UTF8.GetString($Response.Content)
    } else {
        [string]$Response.Content
    }
    Write-UnixFile $RawContent $Dest
}

function Show-Help {
    @"
Usage: install.ps1 <command>

Commands:
  hooks       Install global commit-msg and pre-push hooks for all repositories
  check       Verify whether the hooks are active
  uninstall   Remove the global hooks and unset core.hooksPath
  workflow    Add the GitHub Actions workflow to the current repository
  ruleset     Require the workflow check on the default branch (needs gh)
  help        Show this message
"@ | Write-Host
}

switch ($Command.ToLowerInvariant()) {
    "hooks" {
        Require-Command "git"
        New-Item -ItemType Directory -Force -Path $HooksDir | Out-Null
        Fetch-File "hooks/commit-msg" (Join-Path $HooksDir "commit-msg")
        Fetch-File "hooks/pre-push" (Join-Path $HooksDir "pre-push")

        $Prev = (git config --global --get core.hooksPath 2>$null)
        if ($Prev -and ($Prev -ne $HooksDirGit)) {
            Write-Warning "replacing previous global core.hooksPath ($Prev)"
        }
        git config --global core.hooksPath "$HooksDirGit"
        if ($LASTEXITCODE -ne 0) { throw "failed to set global core.hooksPath" }
        Write-Host "hooks installed for every repository on this machine, including future clones"
    }
    "uninstall" {
        Require-Command "git"
        Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $HooksDir "commit-msg")
        Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $HooksDir "pre-push")
        $Prev = (git config --global --get core.hooksPath 2>$null)
        if ($Prev -eq $HooksDirGit) {
            git config --global --unset core.hooksPath 2>$null | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "failed to unset global core.hooksPath" }
        }
        Write-Host "hooks removed"
    }
    "workflow" {
        New-Item -ItemType Directory -Force -Path ".github\workflows" | Out-Null
        Fetch-File ".github/workflows/$RulesetName.yml" ".github\workflows\$RulesetName.yml"
        Write-Host "workflow added. Commit and push it, then run: .\install.ps1 ruleset"
    }
    "ruleset" {
        Require-Command "git"
        Require-Command "gh"
        $Remote = (git config --get remote.origin.url)
        if ($LASTEXITCODE -ne 0 -or -not $Remote) {
            throw "failed to read origin remote URL"
        }
        $CleanRemote = $Remote -replace '\.git$', ''
        if ($CleanRemote -notmatch '[:/]([^/]+/[^/]+)$') {
            throw "cannot find the GitHub repository in origin ($Remote)"
        }
        $Repo = $Matches[1]
        $OldId = @(gh api "repos/$Repo/rulesets" --jq ".[] | select(.name == `"$RulesetName`") | .id") | Select-Object -First 1
        if ($LASTEXITCODE -ne 0) { throw "failed to query GitHub rulesets for $Repo" }
        $Body = @{
            name        = $RulesetName
            target      = "branch"
            enforcement = "active"
            conditions  = @{ ref_name = @{ include = @("~DEFAULT_BRANCH"); exclude = @() } }
            rules       = @(
                @{
                    type       = "required_status_checks"
                    parameters = @{
                        required_status_checks             = @(@{ context = $RulesetName })
                        strict_required_status_checks_policy = $false
                    }
                }
            )
        } | ConvertTo-Json -Depth 10

        if ($OldId) {
            $Body | gh api -X PUT "repos/$Repo/rulesets/$OldId" --input - | Out-Null
        } else {
            $Body | gh api -X POST "repos/$Repo/rulesets" --input - | Out-Null
        }
        if ($LASTEXITCODE -ne 0) { throw "failed to update GitHub ruleset for $Repo" }
        Write-Host "ruleset active on the default branch of $Repo"
    }
    "check" {
        Require-Command "git"
        $TmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("no-ai-coauthor-" + [guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Force -Path $TmpDir | Out-Null
        try {
            $MsgFile = Join-Path $TmpDir "msg"
            $CleanFile = Join-Path $TmpDir "clean"
            Write-UnixFile "x`n`nCo-authored-by: x <x@x>`n" $MsgFile
            Write-UnixFile "clean`n" $CleanFile

            $InRepo = $false
            git rev-parse --git-dir 2>$null | Out-Null
            if ($LASTEXITCODE -eq 0) { $InRepo = $true }

            if ($InRepo) {
                git hook run commit-msg --ignore-missing -- "$CleanFile" 2>$null | Out-Null
                if ($LASTEXITCODE -ne 0) { throw "check requires Git 2.38+ (git hook run --ignore-missing)" }
                git hook run commit-msg --ignore-missing -- "$MsgFile" 2>$null | Out-Null
                $State = if ($LASTEXITCODE -eq 0) { "not active in this repository (run: .\install.ps1 hooks)" } else { "active" }
                git config --local --get core.hooksPath 2>$null | Out-Null
                if ($LASTEXITCODE -eq 0) {
                    Write-Warning "this repository sets its own core.hooksPath, which replaces the global hooks"
                }
            } else {
                $TmpRepo = Join-Path $TmpDir "repo"
                git init -q "$TmpRepo"
                if ($LASTEXITCODE -ne 0) { throw "failed to initialize temporary git repo" }
                git -C "$TmpRepo" hook run commit-msg --ignore-missing -- "$CleanFile" 2>$null | Out-Null
                if ($LASTEXITCODE -ne 0) { throw "check requires Git 2.38+ (git hook run --ignore-missing)" }
                git -C "$TmpRepo" hook run commit-msg --ignore-missing -- "$MsgFile" 2>$null | Out-Null
                $State = if ($LASTEXITCODE -eq 0) { "not active (run: .\install.ps1 hooks)" } else { "active" }
            }
            Write-Host "hooks: $State"
        } finally {
            Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $TmpDir
        }
    }
    "help" { Show-Help }
    "-h"   { Show-Help }
    "--help" { Show-Help }
    default {
        Show-Help
        exit 1
    }
}
