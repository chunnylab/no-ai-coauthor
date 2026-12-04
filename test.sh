#!/bin/sh
# End to end check for the hooks, run against a throwaway HOME.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
export HOME=$(mktemp -d)
trap 'rm -rf "$HOME"' EXIT
git config --global user.name Tester
git config --global user.email tester@example.invalid
git config --global init.defaultBranch main

"$here/install.sh" | grep -q 'Usage:' || { echo "FAIL: help output missing" >&2; exit 1; }
"$here/install.sh" hooks

git init -q "$HOME/r"
cd "$HOME/r"
git init -q --bare "$HOME/up"
git remote add origin "$HOME/up"

fail() { echo "FAIL: $1" >&2; exit 1; }
ok() { echo "ok: $1"; }
trailer() { printf 'Work\n\nCo-authored-by: Claude <noreply@anthropic.com>\n'; }
commit() { git commit -q --allow-empty "$@"; }
rejected() { if "$@" >/dev/null; then return 1; fi; }

rejected commit -q -m "$(trailer)" 2>/dev/null || fail "trailer accepted"
rejected commit -q -m x -m 'CO-AUTHORED-BY: someone <a@b.c>' 2>/dev/null || fail "uppercase trailer accepted"
rejected commit -q -m "$(printf 'x\r\n\r\n  Co-authored-by: Claude <noreply@anthropic.com>\r\n')" 2>/dev/null || fail "indented/CRLF trailer accepted"
ok "commit-msg rejects co-author trailers in any case or spacing"

commit -m clean || fail "clean commit rejected"
for who in AUTHOR COMMITTER; do
	env "GIT_${who}_EMAIL=noreply@anthropic.com" git commit -q --allow-empty --no-verify -m "bad ${who}"
	rejected git push -q origin main 2>"$HOME/err" || fail "push with a bad $who address went through"
	grep -q noreply@anthropic.com "$HOME/err" || fail "push error does not name the address"
	git reset -q --hard HEAD~1
done
ok "pre-push stops commits whose author or committer address is on the blocked list"

commit --no-verify -m "$(trailer)"
rejected git push -q origin main 2>"$HOME/err" || fail "push with a trailer commit went through"
grep -q Co-authored-by "$HOME/err" || fail "push error does not name the trailer"
git reset -q --hard HEAD~1
ok "pre-push stops a trailer commit made with --no-verify"

git push -q origin main || fail "clean push rejected"
ok "clean push passes"

mkdir -p .git/hooks
printf '#!/bin/sh\necho ran > own-hook\n' >.git/hooks/commit-msg
chmod +x .git/hooks/commit-msg
commit -m chained || fail "commit with a repository hook rejected"
[ -f own-hook ] || fail "repository hook did not run"
ok "the repository's own hooks still run"

printf '#!/bin/sh\ncat > own-push-stdin\n' >.git/hooks/pre-push
chmod +x .git/hooks/pre-push
commit --no-verify -m "$(trailer)"
rejected git push -q origin main 2>"$HOME/err" || fail "pre-push bypassed when repository pre-push hook drained stdin"
[ -s own-push-stdin ] || fail "repository pre-push hook did not receive stdin"
git reset -q --hard HEAD~1
rm .git/hooks/pre-push own-push-stdin
ok "pre-push chains repository hook without losing stdin"

git checkout -q -b temp-del
git push -q origin temp-del || fail "clean branch push rejected"
git push -q origin :temp-del || fail "branch deletion push rejected"
git checkout -q main
git branch -q -D temp-del
ok "pre-push allows branch deletion"

cp "$here/hooks/commit-msg" .git/hooks/commit-msg
rejected commit -q -m "$(trailer)" 2>/dev/null || fail "hook placed in a repository did not reject"
ok "the hook also works when copied into one repository's hooks folder"
rm .git/hooks/commit-msg

"$here/install.sh" check | grep -q 'hooks: active' || fail "check did not report active hooks"
(cd "$HOME" && "$here/install.sh" check | grep -q 'hooks: active') || fail "check outside repo did not report active hooks"

git config --local core.hooksPath .custom-hooks
"$here/install.sh" check 2>"$HOME/warn" >/dev/null || true
grep -q 'core.hooksPath' "$HOME/warn" || fail "check did not warn about local core.hooksPath"
git config --local --unset core.hooksPath
ok "check works inside and outside repositories and warns on local core.hooksPath"

"$here/install.sh" uninstall >/dev/null
"$here/install.sh" uninstall >/dev/null
commit -q -m "$(trailer)" || fail "clean commits still rejected after uninstall"
if "$here/install.sh" check 2>/dev/null | grep -q 'hooks: active'; then fail "check reported active hooks after uninstall"; fi
ok "uninstall is idempotent, removes the hooks, and check reports it"
echo "all passed"
