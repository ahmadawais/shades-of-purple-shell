# Shades of Purple for zsh

Powerline zsh prompt for [Shades of Purple](https://github.com/ahmadawais/shades-of-purple-vscode).

![Shades of Purple zsh prompt: every git and PR state](images/preview.png)

- Failed command ✘, root ⚡, background jobs ⚙, current directory, git branch (yellow + `±` when dirty).
- GitHub repos: ⌘-click the branch to open it on GitHub. Its PR shows as `#123` (opens the PR), colored by status: open, draft, merged, closed.

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/ahmadawais/shades-of-purple-shell/main/install.sh | bash
```

Re-run to update. Oh My Zsh: sets `ZSH_THEME="shades-of-purple"`. Plain zsh: sources `~/.zsh/shades-of-purple.zsh-theme` from `~/.zshrc`. `bash -s -- --no-rc` only drops the file in place.

## Needs

- **Glyphs:** Ghostty draws them. Other terminals need a [Powerline](https://github.com/powerline/fonts) or [Nerd](https://www.nerdfonts.com) font.
- **Colors:** Shades of Purple terminal colors. In Ghostty, `theme = "Shades of Purple"`; for iTerm2, use [Shades-of-Purple-iTerm2](https://github.com/ahmadawais/shades-of-purple-iterm2).
- **PR numbers:** [`gh`](https://cli.github.com), logged in. Looked up in the background and cached for 5 min, so the prompt never waits. Turn off with `SOP_PROMPT_PR=0`.
- **Links:** a terminal with OSC 8 hyperlinks (Ghostty, iTerm2, WezTerm, Kitty).

## Preview

`scripts/preview.sh` regenerates `images/preview.png`: fake repos, the real theme, headless Chrome.

## License

MIT © [Ahmad Awais](https://twitter.com/MrAhmadAwais/)
