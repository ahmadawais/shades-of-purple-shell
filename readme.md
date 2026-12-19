# Shades of Purple for zsh

Powerline zsh prompt for [Shades of Purple](https://github.com/ahmadawais/shades-of-purple-vscode).

![Shades of Purple zsh prompt: every git and PR state](images/preview.png)

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/ahmadawais/shades-of-purple-shell/main/install.sh | bash
```

Re-run to update. Oh My Zsh: sets `ZSH_THEME="shades-of-purple"`. Plain zsh: sources `~/.zsh/shades-of-purple.zsh-theme` from `~/.zshrc`. `bash -s -- --no-rc` only drops the file in place.

## What it shows

| Segment | Shows |
|---|---|
| status | `✘` last command failed, `⚡` root, `⚙` background jobs |
| dir | current directory |
| git | branch: green, yellow + `±` when dirty. `⇡2⇣1` ahead/behind. `REBASE 2/5`, `MERGING`, `CHERRY-PICKING`… |
| pr | `#123` in GitHub's color: open, draft, merged, closed. CI `✓` `✗` `●`. Review `★` approved, `✎` changes requested |
| time | `4.2s`, dim at the far right, when the last command took 3s+ |

On GitHub repos, ⌘-click the branch, `#123` or the CI mark to open them.

PR data comes from [`gh`](https://cli.github.com) in the background: the prompt never waits, it redraws when the data lands. Cached for 5 min (30s while CI runs); `gh pr …` and `git push` refresh it at once. Only branches with an upstream are looked up.

| Setting | Does |
|---|---|
| `SOP_PROMPT_PR=0` | no PR lookup |
| `SOP_PROMPT_SLOW=10` | show command time from 10s (default 3) |

## Needs

- **Glyphs:** Ghostty draws them. Other terminals: a [Powerline](https://github.com/powerline/fonts) or [Nerd](https://www.nerdfonts.com) font.
- **Colors:** Shades of Purple terminal colors. Ghostty: built in, select it with `theme = "Shades of Purple"` in its config (⌘,). iTerm2: [Shades-of-Purple-iTerm2](https://github.com/ahmadawais/shades-of-purple-iterm2).
- **Links:** OSC 8 hyperlinks (Ghostty, iTerm2, WezTerm, Kitty).
- **Font (taste):** I use [Operator Mono](https://www.typography.com/fonts/operator/styles/) (paid). Free pick: [Fira Code](https://github.com/tonsky/FiraCode).

`scripts/preview.sh` regenerates the image above: fake repos, the real theme, headless Chrome.

## Shades of Purple everywhere

- [VS Code](https://github.com/ahmadawais/shades-of-purple-vscode): the flagship theme
- Terminals: [iTerm2](https://github.com/ahmadawais/shades-of-purple-iterm2) · [Hyper](https://github.com/ahmadawais/shades-of-purple-hyper) · [Alacritty](https://github.com/ahmadawais/shades-of-purple-alacritty) · [Konsole](https://github.com/ahmadawais/shades-of-purple-konsole) · [Windows Terminal](https://github.com/ahmadawais/shades-of-purple-windows-terminal) · [Cygwin](https://github.com/ahmadawais/Shades-of-Purple-Cygwin) · Ghostty (built in, select it: `theme = "Shades of Purple"` in its config, ⌘,)
- Code: [Bat](https://github.com/ahmadawais/shades-of-purple-bat-theme) · [HighlightJS](https://github.com/ahmadawais/Shades-of-Purple-HighlightJS) · [Prism](https://github.com/FormidableLabs/prism-react-renderer/blob/master/src/themes/shadesOfPurple.js) · [Code Surfer](https://github.com/pomber/code-surfer#themes)
- Apps: [Chrome](https://chrome.google.com/webstore/detail/ljeonhoonibcofjepiphcekbihoiaife) · [Alfred](https://github.com/ahmadawais/shades-of-purple-alfred) · [Slack](https://github.com/ahmadawais/shades-of-purple-slack) · [WordPress](https://ahmadawais.com/shades-of-purple-wordpress/)

## License

MIT © [Ahmad Awais](https://twitter.com/MrAhmadAwais/)
