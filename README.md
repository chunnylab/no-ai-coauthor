# no-ai-coauthor

Keep AI coding assistants off your GitHub **Contributors** list across every repository on your machine.

Many AI tools automatically append a `Co-authored-by` line to commit messages. GitHub reads that line and adds the AI tool as a contributor on your repository page. **no-ai-coauthor** stops that before it ever reaches GitHub.

![Comparison: Without protection (Today), Worst case (all AI tools), and With no-ai-coauthor (Protected)](assets/comparison.png)

> **Note:** This prevents future commits from adding AI tools as contributors. Past commits that already carry a `Co-authored-by` line remain in Git history unless rewritten.

## Worst-Case Scenario in the Future

Right now, Claude is the main assistant adding a `Co-authored-by` trailer by default, so an unprotected repository usually shows one extra entry. Other providers can adopt the same practice at any time. If Copilot, Codex, Gemini, Cursor, Windsurf, Devin, Grok, and others start appending co-author trailers, your Contributors sidebar will fill up with tool accounts across every project you touch.

Because **no-ai-coauthor** blocks any `Co-authored-by` trailer at commit and push time rather than matching one vendor's name, installing it once protects your repositories against future AI tools as well.

## Install in One Command

Run once on your machine. Every existing repository and future clone is covered automatically.

**macOS / Linux:**

```sh
curl -fsSL https://raw.githubusercontent.com/chunnylab/no-ai-coauthor/v1.0.0/install.sh | sh
```

**Windows (PowerShell):**

```powershell
irm https://raw.githubusercontent.com/chunnylab/no-ai-coauthor/v1.0.0/install.ps1 | iex
```

Requires `git`. On Windows, Git for Windows provides everything needed.

## Why Use This

- **Set up once, works everywhere**: Protects every repository on your machine with a single command.
- **Safe with existing project setups**: Any hooks already inside a repository continue to run normally.
- **Catches mistakes before they go public**: Blocks `Co-authored-by` trailers at commit time and double-checks again before `git push`.
- **Works on macOS, Linux, and Windows**: No Node.js, Python, or extra runtime required.
- **Optional team protection on GitHub**: Includes a ready-to-use GitHub check to block AI co-author lines in pull requests and commits from any contributor.

## Verify or Uninstall

**macOS / Linux:**

```sh
curl -fsSL https://raw.githubusercontent.com/chunnylab/no-ai-coauthor/v1.0.0/install.sh | sh -s -- check
curl -fsSL https://raw.githubusercontent.com/chunnylab/no-ai-coauthor/v1.0.0/install.sh | sh -s -- uninstall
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

If you installed via `irm ... | iex` without cloning the repository, you can also run `check` or `uninstall` directly:

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/chunnylab/no-ai-coauthor/v1.0.0/install.ps1))) check
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/chunnylab/no-ai-coauthor/v1.0.0/install.ps1))) uninstall
```

## Optional: Protect Your GitHub Repository

If you collaborate with a team, you can also block AI co-author lines directly on GitHub (requires `gh` CLI):

**macOS / Linux:**

```sh
./install.sh workflow
git add .github/workflows/no-ai-attribution.yml && git commit -m "ci: block AI co-author trailers" && git push
./install.sh ruleset
```

**Windows (PowerShell):**

```powershell
.\install.ps1 workflow
git add .github/workflows/no-ai-attribution.yml && git commit -m "ci: block AI co-author trailers" && git push
.\install.ps1 ruleset
```

## Security and Transparency

- **Pinned release**: The install commands point to tag `v1.0.0` rather than a moving branch.
- **No background process or auto-update**: After installation, only two plain shell scripts (`commit-msg` and `pre-push`) sit in `~/.config/git/hooks`. Nothing phones home or updates itself.
- **Inspect locally first**: If you prefer not to pipe from a URL, clone the tag, read the files, and install from disk:

```sh
git clone --branch v1.0.0 --depth 1 https://github.com/chunnylab/no-ai-coauthor.git
cd no-ai-coauthor
./install.sh hooks
```

## Commands

- `hooks`: Install protection globally for all repositories
- `check`: Verify whether protection is active
- `uninstall`: Remove global protection
- `workflow`: Add the GitHub check to the current repository
- `ruleset`: Enforce the GitHub check on the default branch

## License

[MIT](LICENSE)
