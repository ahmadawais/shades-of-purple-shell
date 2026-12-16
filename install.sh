#!/usr/bin/env bash
# Installs (or updates) the Shades of Purple zsh prompt. Safe to re-run.
#   curl -fsSL https://raw.githubusercontent.com/ahmadawais/shades-of-purple-shell/main/install.sh | bash
# Oh My Zsh: theme goes to $ZSH_CUSTOM/themes, ZSH_THEME is set in ~/.zshrc.
# Plain zsh: theme goes to ~/.zsh, ~/.zshrc sources it.
# --no-rc: only put the theme file in place, leave ~/.zshrc alone.
set -euo pipefail

URL="https://raw.githubusercontent.com/ahmadawais/shades-of-purple-shell/main/zsh/shades-of-purple.zsh-theme"
NAME="shades-of-purple.zsh-theme"
ZSHRC="${ZDOTDIR:-$HOME}/.zshrc"
EDIT_RC=1
[[ "${1:-}" == "--no-rc" ]] && EDIT_RC=0

OMZ="${ZSH:-$HOME/.oh-my-zsh}"
if [[ -d "$OMZ" ]]; then
	DEST="${ZSH_CUSTOM:-$OMZ/custom}/themes/$NAME"
else
	DEST="$HOME/.zsh/$NAME"
fi
mkdir -p "$(dirname "$DEST")"

# From a clone: copy the local file. Piped from curl: download it.
SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-.}")" 2>/dev/null && pwd || true)"
TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT
if [[ -n "$SRC_DIR" && -f "$SRC_DIR/zsh/$NAME" ]]; then
	cp "$SRC_DIR/zsh/$NAME" "$TMP"
else
	curl -fsSL "$URL" -o "$TMP"
fi
if cmp -s "$TMP" "$DEST"; then
	echo "Theme up to date: $DEST"
else
	cp "$TMP" "$DEST"
	echo "Theme installed: $DEST"
fi

[[ $EDIT_RC == 1 ]] || exit 0
touch "$ZSHRC"
if [[ -d "$OMZ" ]]; then
	if grep -q '^ZSH_THEME="shades-of-purple"' "$ZSHRC"; then
		echo "ZSH_THEME already set in $ZSHRC"
	else
		cp "$ZSHRC" "$ZSHRC.backup.$(date +%Y%m%d%H%M%S)"
		awk '/^ZSH_THEME=/ { print "ZSH_THEME=\"shades-of-purple\""; done = 1; next } { print }
			END { if (!done) print "ZSH_THEME=\"shades-of-purple\"" }' "$ZSHRC" >"$TMP"
		cat "$TMP" >"$ZSHRC"
		echo "Set ZSH_THEME=\"shades-of-purple\" in $ZSHRC"
	fi
else
	LINE="source \"\$HOME/.zsh/$NAME\" # Shades of Purple prompt"
	if grep -qF "$NAME" "$ZSHRC"; then
		echo "$ZSHRC already loads the theme"
	else
		printf '\n%s\n' "$LINE" >>"$ZSHRC"
		echo "Added to $ZSHRC: $LINE"
	fi
fi
echo "Open a new terminal (or: exec zsh) to see it."
