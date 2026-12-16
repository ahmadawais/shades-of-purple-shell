# vim:ft=zsh ts=2 sw=2 sts=2
#
# Shades of Purple: a Powerline-style zsh prompt.
# https://github.com/ahmadawais/shades-of-purple-shell
# Forked from agnoster's theme: https://gist.github.com/3712874
#
# Works with Oh My Zsh (ZSH_THEME="shades-of-purple") or plain zsh (source this file).
# Needs a font with Powerline glyphs, or a terminal that draws them itself (Ghostty does).
#
# Shows only what's relevant: last command failed, root, background jobs, the current
# directory and, inside a git repo, the branch (yellow with ± when dirty).
#
# On GitHub repos the branch is a link to its commits and, when the branch has an open
# pull request, #123 after it links to the PR. Links are OSC 8 hyperlinks: ⌘-click in
# Ghostty, iTerm2, WezTerm, Kitty. PR numbers come from the GitHub CLI (gh), fetched in
# the background and cached for 5 minutes, so the prompt never waits on the network:
# a new PR shows up on the next prompt. Turn the lookup off with SOP_PROMPT_PR=0.

setopt prompt_subst
zmodload -F zsh/stat b:zstat 2>/dev/null
zmodload zsh/datetime 2>/dev/null

### Segment drawing.

CURRENT_BG='NONE'
SEGMENT_SEPARATOR=$'\ue0b0'

# Begin a segment. Takes background and foreground; both can be omitted.
prompt_segment() {
  local bg fg
  [[ -n $1 ]] && bg="%K{$1}" || bg="%k"
  [[ -n $2 ]] && fg="%F{$2}" || fg="%f"
  if [[ $CURRENT_BG != 'NONE' && $1 != $CURRENT_BG ]]; then
    echo -n " %{$bg%F{$CURRENT_BG}%}$SEGMENT_SEPARATOR%{$fg%} "
  else
    echo -n "%{$bg%}%{$fg%} "
  fi
  CURRENT_BG=$1
  [[ -n $3 ]] && echo -n $3
}

# End the prompt, closing any open segments.
prompt_end() {
  if [[ -n $CURRENT_BG ]]; then
    echo -n " %{%k%F{$CURRENT_BG}%}$SEGMENT_SEPARATOR"
  else
    echo -n "%{%k%}"
  fi
  echo -n "%{%f%}"
  CURRENT_BG=''
}

### Links.

# OSC 8 hyperlink: $1 = URL, $2 = text. The escapes are zero-width (%{ %}).
_sop_link() {
  print -rn -- "%{"$'\e]8;;'"${1//\%/%%}"$'\e\\'"%}$2%{"$'\e]8;;\e\\'"%}"
}

# https://github.com/<owner>/<repo> for origin, or nothing if it isn't on GitHub.
_sop_github_url() {
  local url
  url=$(git remote get-url origin 2>/dev/null) || return 1
  case $url in
    git@github.com:*) url="https://github.com/${url#git@github.com:}" ;;
    *://*github.com/*) url="https://github.com/${url#*github.com/}" ;;
    *) return 1 ;;
  esac
  print -rn -- "${url%.git}"
}

# "<number> <OPEN|DRAFT|MERGED|CLOSED>" of the PR for branch $2 of GitHub repo $1, from
# the cache. A stale or missing entry starts a background refresh: the result shows up
# on the next prompt.
_sop_pr() {
  [[ ${SOP_PROMPT_PR:-1} == 0 ]] && return
  (( $+commands[gh] )) || return
  local dir=${XDG_CACHE_HOME:-$HOME/.cache}/shades-of-purple/pr
  local key="${1#https://github.com/}@$2"
  local file="$dir/${key//\//%}"
  local -a mtime
  if ! zstat -A mtime +mtime -- "$file" 2>/dev/null || (( EPOCHSECONDS - mtime[1] > 300 )); then
    [[ -d $dir ]] || mkdir -p -- "$dir"
    # Touch first so the next prompts don't start another lookup while this one runs.
    : >>| "$file" && touch -- "$file"
    (
      gh pr view "$2" --json number,state,isDraft \
        --jq '"\(.number) \(if .isDraft and .state == "OPEN" then "DRAFT" else .state end)"' \
        >| "$file.$$" 2>/dev/null && mv -f -- "$file.$$" "$file" || rm -f -- "$file.$$"
    ) </dev/null >/dev/null 2>&1 &!
  fi
  [[ -r $file ]] && print -rn -- "$(<"$file")"
}

### Prompt components.
# Each component draws itself, and hides itself if there's nothing to show.

# Context: shown for another user or over SSH.
prompt_context() {
  if [[ $USERNAME != "$DEFAULT_USER" || -n $SSH_CLIENT ]]; then
    prompt_segment black default "%(!.%{%F{yellow}%}.)❯"
  fi
}

# Git: branch (or detached commit), dirty status, then the PR colored by status
# (Shades of Purple palette: open green, draft lavender, merged purple, closed pink).
prompt_git() {
  git rev-parse --is-inside-work-tree &>/dev/null || return
  local branch sha ref dirty url pr state
  [[ -n $(git status --porcelain 2>/dev/null | head -1) ]] && dirty='±'
  url=$(_sop_github_url)
  if branch=$(git symbolic-ref --short HEAD 2>/dev/null); then
    ref=" ${branch//\%/%%}"
    [[ -n $url ]] && ref=$(_sop_link "$url/tree/${branch//\#/%23}" "$ref")
  else
    sha=$(git rev-parse --short HEAD 2>/dev/null)
    ref="➦ $sha"
    [[ -n $url && -n $sha ]] && ref=$(_sop_link "$url/commit/$sha" "$ref")
  fi
  if [[ -n $dirty ]]; then
    prompt_segment yellow black
  else
    prompt_segment green black
  fi
  print -rn -- "$ref$dirty"
  if [[ -n $url && -n $branch ]]; then
    pr=$(_sop_pr "$url" "$branch")
    state=${pr#* }
    pr=${pr%% *}
    if [[ $pr == <-> ]]; then
      case $state in
        DRAFT) prompt_segment '#A599E9' black ;;
        MERGED) prompt_segment '#B362FF' black ;;
        CLOSED) prompt_segment '#FF628C' black ;;
        *) prompt_segment '#A5FF90' black ;;
      esac
      print -rn -- "$(_sop_link "$url/pull/$pr" "#$pr")"
    fi
  fi
}

# Dir: current working directory.
prompt_dir() {
  prompt_segment blue black '%~'
}

# Status: last command failed, root, background jobs.
prompt_status() {
  local -a symbols
  [[ $RETVAL -ne 0 ]] && symbols+="%{%F{red}%}✘"
  [[ $UID -eq 0 ]] && symbols+="%{%F{yellow}%}⚡"
  [[ $(jobs -l | wc -l) -gt 0 ]] && symbols+="%{%F{cyan}%}⚙"
  [[ -n "$symbols" ]] && prompt_segment black default "$symbols"
}

## Main prompt.
build_prompt() {
  RETVAL=$?
  prompt_status
  prompt_context
  prompt_dir
  prompt_git
  prompt_end
}

PROMPT='%{%f%b%k%}$(build_prompt) '
