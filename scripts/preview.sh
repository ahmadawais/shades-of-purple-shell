#!/usr/bin/env bash
# Regenerates images/preview.png: one prompt per git/PR state, rendered by the real theme.
# Fake repos + a pre-filled PR cache (no GitHub calls), then ANSI → HTML → headless Chrome.
# macOS + Google Chrome + Operator Mono (falls back to any monospace font).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
THEME="$ROOT/zsh/shades-of-purple.zsh-theme"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/home" "$TMP/cache/shades-of-purple/pr"

# repo dir, branch, clean|dirty, cached PR ("<number> <STATE>" or empty), [detached]
repo() {
	local d="$TMP/home/$1"
	mkdir -p "$d"
	git -C "$d" init -q -b "$2"
	git -C "$d" remote add origin git@github.com:ahmadawais/demo.git
	echo x >"$d/a"
	git -C "$d" add a
	git -C "$d" -c user.name=demo -c user.email=demo@example.com -c core.hooksPath=/dev/null commit -qm init
	[[ $3 == dirty ]] && echo y >>"$d/a"
	[[ ${5:-} == detached ]] && git -C "$d" checkout -q --detach
	printf '%s' "$4" >"$TMP/cache/shades-of-purple/pr/ahmadawais%demo@${2//\//%}"
}

repo clean main clean ""
repo dirty main dirty ""
repo open feat/send-queued-now clean "7811 OPEN"
repo open-dirty feat/send-queued-now-2 dirty "7812 OPEN"
repo draft feat/new-sidebar clean "7790 DRAFT"
repo merged fix/login-redirect clean "7702 MERGED"
repo closed chore/old-experiment clean "7650 CLOSED"
repo detached main clean "" detached

args=()
for row in "clean=clean, no PR" "dirty=uncommitted changes" "open=open PR" "open-dirty=open PR + changes" \
	"draft=draft PR" "merged=merged PR" "closed=closed PR" "detached=detached HEAD"; do
	name=${row%%=*}
	(cd "$TMP/home/$name" && HOME="$TMP/home" XDG_CACHE_HOME="$TMP/cache" \
		zsh -f -c "source '$THEME'; print -rP -- \"\$(build_prompt)\"") >"$TMP/$name.ansi"
	args+=("$TMP/$name.ansi=${row#*=}")
done

python3 -I "$ROOT/scripts/ansi2html.py" "$TMP/preview.html" "${args[@]}"
"$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=2 \
	--window-size=1300,560 --screenshot="$ROOT/images/preview.png" "file://$TMP/preview.html" 2>/dev/null
echo "Wrote $ROOT/images/preview.png"
