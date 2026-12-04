#!/bin/sh
# Keeps AI tools off the GitHub contributor list. Needs git; the GitHub half also needs gh.
set -eu

repo_slug=${NO_AI_COAUTHOR_REPO:-chunnylab/no-ai-coauthor}
repo_ref=${NO_AI_COAUTHOR_REF:-v1.0.0}
raw_base="https://raw.githubusercontent.com/$repo_slug/$repo_ref"

here=
if [ -n "${0:-}" ] && [ -f "$0" ]; then
	here=$(cd "$(dirname "$0")" && pwd)
fi

hooks_dir=${XDG_CONFIG_HOME:-$HOME/.config}/git/hooks
ruleset_name=no-ai-attribution

if [ -n "$here" ] && [ -f "$here/hooks/commit-msg" ]; then
	local_mode=1
	default_cmd=help
else
	local_mode=0
	default_cmd=hooks
fi
command=${1:-$default_cmd}

need_cmd() {
	command -v "$1" >/dev/null 2>&1 || {
		echo "missing required command: $1" >&2
		exit 1
	}
}

fetch_file() {
	rel=$1
	dest=$2
	if [ "$local_mode" = 1 ] && [ -f "$here/$rel" ]; then
		cp "$here/$rel" "$dest"
		return
	fi
	url="$raw_base/$rel"
	if command -v curl >/dev/null 2>&1; then
		curl -fsSL "$url" -o "$dest"
	elif command -v wget >/dev/null 2>&1; then
		wget -qO "$dest" "$url"
	else
		echo "need curl or wget to download $url" >&2
		exit 1
	fi
}

print_help() {
	cat <<EOF
Usage: ${0##*/} <command>

Commands:
  hooks       Install global commit-msg and pre-push hooks for all repositories
  check       Verify whether the hooks are active
  uninstall   Remove the global hooks and unset core.hooksPath
  workflow    Add the GitHub Actions workflow to the current repository
  ruleset     Require the workflow check on the default branch (needs gh)
  help        Show this message
EOF
}

case "$command" in
hooks)
	need_cmd git
	mkdir -p "$hooks_dir"
	fetch_file "hooks/commit-msg" "$hooks_dir/commit-msg"
	fetch_file "hooks/pre-push" "$hooks_dir/pre-push"
	chmod +x "$hooks_dir/commit-msg" "$hooks_dir/pre-push"
	prev=$(git config --global --get core.hooksPath 2>/dev/null || true)
	if [ -n "$prev" ] && [ "$prev" != "$hooks_dir" ]; then
		echo "note: replacing previous global core.hooksPath ($prev)" >&2
	fi
	git config --global core.hooksPath "$hooks_dir"
	echo "hooks installed for every repository on this machine, including future clones"
	;;
uninstall)
	need_cmd git
	rm -f "$hooks_dir/commit-msg" "$hooks_dir/pre-push"
	prev=$(git config --global --get core.hooksPath 2>/dev/null || true)
	if [ "$prev" = "$hooks_dir" ]; then
		git config --global --unset core.hooksPath 2>/dev/null || true
	fi
	echo "hooks removed"
	;;
workflow)
	mkdir -p .github/workflows
	fetch_file ".github/workflows/$ruleset_name.yml" ".github/workflows/$ruleset_name.yml"
	echo "workflow added. Commit and push it, then run: ${0##*/} ruleset"
	;;
ruleset)
	need_cmd git
	need_cmd gh
	remote=$(git config --get remote.origin.url)
	clean=${remote%.git}
	repo=$(printf '%s' "$clean" | sed -nE 's#.*[:/]([^/]+/[^/]+)$#\1#p')
	[ -n "$repo" ] || { echo "cannot find the GitHub repository in origin ($remote)" >&2; exit 1; }
	old=$(gh api "repos/$repo/rulesets" --jq ".[] | select(.name == \"$ruleset_name\") | .id")
	body=$(printf '{
		"name": "%s", "target": "branch", "enforcement": "active",
		"conditions": {"ref_name": {"include": ["~DEFAULT_BRANCH"], "exclude": []}},
		"rules": [{"type": "required_status_checks", "parameters": {
			"required_status_checks": [{"context": "%s"}],
			"strict_required_status_checks_policy": false}}]}' "$ruleset_name" "$ruleset_name")
	if [ -n "$old" ]; then
		method=PUT; url="repos/$repo/rulesets/$old"
	else
		method=POST; url="repos/$repo/rulesets"
	fi
	printf "%s" "$body" | gh api -X "$method" "$url" --input - >/dev/null
	echo "ruleset active on the default branch of $repo"
	;;
check)
	need_cmd git
	tmp_dir=$(mktemp -d)
	trap 'rm -rf "$tmp_dir"' EXIT
	msg="$tmp_dir/msg"
	clean_msg="$tmp_dir/clean"
	printf 'x\n\nCo-authored-by: x <x@x>\n' >"$msg"
	printf 'clean\n' >"$clean_msg"
	if git rev-parse --git-dir >/dev/null 2>&1; then
		if ! git hook run commit-msg --ignore-missing -- "$clean_msg" >/dev/null 2>&1; then
			echo "check requires Git 2.38+ (git hook run --ignore-missing)" >&2
			exit 1
		fi
		if git hook run commit-msg --ignore-missing -- "$msg" >/dev/null 2>&1; then
			state="not active in this repository (run: ${0##*/} hooks)"
		else
			state=active
		fi
		if git config --local --get core.hooksPath >/dev/null 2>&1; then
			echo "warning: this repository sets its own core.hooksPath, which replaces the global hooks" >&2
		fi
	else
		git init -q "$tmp_dir/repo"
		if ! git -C "$tmp_dir/repo" hook run commit-msg --ignore-missing -- "$clean_msg" >/dev/null 2>&1; then
			echo "check requires Git 2.38+ (git hook run --ignore-missing)" >&2
			exit 1
		fi
		if git -C "$tmp_dir/repo" hook run commit-msg --ignore-missing -- "$msg" >/dev/null 2>&1; then
			state="not active (run: ${0##*/} hooks)"
		else
			state=active
		fi
	fi
	echo "hooks: $state"
	;;
help|-h|--help)
	print_help
	;;
*)
	print_help >&2
	exit 1
	;;
esac
