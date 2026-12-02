# no-ai-coauthor

Global Git hooks that block `Co-authored-by` trailers and AI author/committer emails across every repository on your machine.

## Why Use This

- **One install for every repo**: Sets global `core.hooksPath` so existing repositories and future clones are covered automatically.
- **Keeps your repo hooks working**: Runs each repository's own `commit-msg` and `pre-push` hooks (including Git worktrees) before checking trailers.
- **Two local layers**: `commit-msg` rejects `Co-authored-by` trailers at commit time, and `pre-push` catches commits created with `--no-verify` or AI email domains (`@anthropic.com`).
- **Optional GitHub enforcement**: Includes a GitHub Actions workflow and `ruleset` command to block `Co-authored-by` trailers in pushed commits and PR descriptions on GitHub.
- **Zero runtime dependencies**: Uses plain `git` and POSIX `sh` (via Git Bash on Windows) with one-line installers for macOS, Linux, and Windows.

## Install

Requires `git`. On Windows, Git for Windows includes Git Bash for running the hooks.

**macOS / Linux:**

```sh
curl -fsSL https://raw.githubusercontent.com/chunnylab/no-ai-coauthor/main/install.sh | sh
```

**Windows (PowerShell):**

```powershell
irm https://raw.githubusercontent.com/chunnylab/no-ai-coauthor/main/install.ps1 | iex
```

## Verify or Uninstall

**macOS / Linux:**

```sh
curl -fsSL https://raw.githubusercontent.com/chunnylab/no-ai-coauthor/main/install.sh | sh -s -- check
curl -fsSL https://raw.githubusercontent.com/chunnylab/no-ai-coauthor/main/install.sh | sh -s -- uninstall
```

**Windows (PowerShell) or from a local clone:**

```sh
./install.sh check
./install.sh uninstall
```

```powershell
.\install.ps1 check
.\install.ps1 uninstall
```

## Commands

- `hooks`: install global `commit-msg` and `pre-push` hooks (`core.hooksPath`)
- `check`: verify whether the hooks are active in the current repository
- `uninstall`: remove the global hooks and unset `core.hooksPath`
- `workflow`: add the GitHub Actions check to `.github/workflows/no-ai-attribution.yml`
- `ruleset`: require the `no-ai-attribution` check on the default branch (needs `gh`)

## GitHub Enforcement (Optional)

Run inside any GitHub repository to block `Co-authored-by` trailers in commits and PR descriptions on GitHub:

```sh
./install.sh workflow
git add .github/workflows/no-ai-attribution.yml && git commit -m "ci: block AI co-author trailers" && git push
./install.sh ruleset
```
