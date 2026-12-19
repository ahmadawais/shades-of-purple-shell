#!/usr/bin/env bash
# Regenerates images/preview.png: one prompt per state, rendered by the real theme.
# Fake repos + a pre-filled PR cache (no GitHub calls), then ANSI → HTML → headless Chrome.
# macOS + Google Chrome + Operator Mono (falls back to any monospace font).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
THEME="$ROOT/zsh/shades-of-purple.zsh-theme"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/home" "$TMP/cache/shades-of-purple/pr"

g() { git -C "$d" -c user.name=demo -c user.email=demo@example.com -c core.hooksPath=/dev/null "$@"; }

# repo <dir> <branch> <cached PR: "<number> <state> <ci> <review>" or empty> [options]
# Options: dirty, ahead, behind, rebase, detached. Every branch tracks origin.
repo() {
	d="$TMP/home/$1"
	mkdir -p "$d"
	g init -q -b "$2"
	g remote add origin git@github.com:ahmadawais/demo.git
	echo x >"$d/a"
	g add a
	g commit -qm init
	g update-ref "refs/remotes/origin/$2" HEAD
	g branch -q --set-upstream-to="origin/$2"
	for opt in "${@:4}"; do
		case $opt in
		ahead) g commit -qm one --allow-empty && g commit -qm two --allow-empty ;;
		behind)
			g commit -qm upstream --allow-empty
			g update-ref "refs/remotes/origin/$2" HEAD
			g reset -q --hard HEAD~1
			;;
		dirty) echo y >>"$d/a" ;;
		detached) g checkout -q --detach ;;
		rebase)
			g checkout -q --detach
			mkdir -p "$d/.git/rebase-merge"
			echo "refs/heads/$2" >"$d/.git/rebase-merge/head-name"
			echo 2 >"$d/.git/rebase-merge/msgnum"
			echo 5 >"$d/.git/rebase-merge/end"
			;;
		esac
	done
	printf '%s' "$3" >"$TMP/cache/shades-of-purple/pr/ahmadawais%demo@${2//\//%}"
}

repo clean main ""
repo dirty main "" dirty
repo sync feat/sync "" behind ahead
repo open feat/send-queued-now "7811 OPEN PASS APPROVED"
repo ci-failed feat/send-queued-now-2 "7812 OPEN FAIL CHANGES_REQUESTED" dirty
repo ci-running feat/search "7815 OPEN PENDING REVIEW_REQUIRED" ahead
repo draft feat/new-sidebar "7790 DRAFT PASS NONE"
repo merged fix/login-redirect "7702 MERGED PASS APPROVED"
repo closed chore/old-experiment "7650 CLOSED NONE NONE"
repo rebase feat/rebase-me "" rebase
repo detached main "" detached
repo slow main ""

args=()
for row in "clean=clean, no PR" "dirty=uncommitted changes" "sync=2 ahead, 1 behind upstream" \
	"open=open PR, CI passed, approved" "ci-failed=CI failed, changes requested" \
	"ci-running=CI running" "draft=draft PR" "merged=merged PR" "closed=closed PR" \
	"rebase=rebase in progress" "detached=detached HEAD" "slow=last command failed after 4.2s"; do
	name=${row%%=*}
	pre=":"
	[[ $name == slow ]] && pre='_sop_start=$(( EPOCHREALTIME - 4.2 )); (exit 1)'
	(cd "$TMP/home/$name" && HOME="$TMP/home" XDG_CACHE_HOME="$TMP/cache" \
		zsh -f -c "source '$THEME'; $pre; _sop_precmd; print -rP -- \"\$(build_prompt)\"; print -rP -- \"\$(prompt_time)\"") >"$TMP/$name.ansi"
	args+=("$TMP/$name.ansi=${row#*=}")
done

python3 -I "$ROOT/scripts/ansi2html.py" "$TMP/preview.html" "${args[@]}"
"$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=2 \
	--window-size=1400,820 --screenshot="$ROOT/images/preview.png" "file://$TMP/preview.html" 2>/dev/null
echo "Wrote $ROOT/images/preview.png"
