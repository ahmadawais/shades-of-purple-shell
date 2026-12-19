# vim:ft=zsh ts=2 sw=2 sts=2
#
# Shades of Purple: a Powerline-style zsh prompt.
# https://github.com/ahmadawais/shades-of-purple-shell
# Forked from agnoster's theme: https://gist.github.com/3712874
#
# Oh My Zsh (ZSH_THEME="shades-of-purple") or plain zsh (source this file). Needs Powerline
# glyphs: a Powerline or Nerd font, or a terminal that draws them itself (Ghostty does).
#
# Segments, each shown only when there's something to show:
#   status   ✘ last command failed, ⚡ root, ⚙ background jobs
#   context  ❯ another user or over SSH
#   dir      current directory
#   git      branch: green, yellow with ± when dirty; ⇡ahead ⇣behind; REBASE 2/5, MERGING…
#   pr       #123 in GitHub's status color, CI ✓ ✗ ●, review ★ approved ✎ changes requested
#   time     4.2s, dim at the far right, when the last command took 3s or more
#
# On GitHub repos the branch, #123 and the CI mark are OSC 8 links: ⌘-click in Ghostty,
# iTerm2, WezTerm, Kitty. PR data comes from the GitHub CLI (gh) in the background, so the
# prompt never waits: it redraws when the data lands. Cached 5 min (30 s while CI runs);
# `gh pr …` and `git push` refresh it right away. Only branches with an upstream are looked up.
#   SOP_PROMPT_PR=0       no PR lookup
#   SOP_PROMPT_SLOW=10    show durations from 10 s (default 3)

setopt prompt_subst
zmodload -F zsh/stat b:zstat 2>/dev/null
zmodload zsh/datetime zsh/parameter 2>/dev/null
autoload -Uz add-zsh-hook

### Segment drawing.

CURRENT_BG='NONE'
SEGMENT_SEPARATOR=$''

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

# OSC 8 hyperlink: $1 = URL, $2 = text. The escapes are zero-width (%{ %}).
_sop_link() {
  print -rn -- "%{"$'\e]8;;'"${1//\%/%%}"$'\e\\'"%}$2%{"$'\e]8;;\e\\'"%}"
}

### State: gathered once per prompt in precmd; the prompt only draws it.

typeset -g RETVAL=0 _sop_start= _sop_took= _sop_jobs=0
typeset -g _sop_git= _sop_branch= _sop_sha= _sop_dirty= _sop_ahead=0 _sop_behind=0
typeset -g _sop_upstream= _sop_action= _sop_url=
typeset -g _sop_pr= _sop_pr_file= _sop_pr_force= _sop_fd= _sop_fd_at=0 _sop_async=0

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

# One `git status` gives branch, commit, upstream, ahead/behind and dirty.
_sop_git_info() {
  _sop_git= _sop_branch= _sop_sha= _sop_dirty= _sop_ahead=0 _sop_behind=0
  _sop_upstream= _sop_action= _sop_url=
  local gd out step total
  gd=$(git rev-parse --git-dir 2>/dev/null) || return
  out=$(git status --porcelain=v2 --branch 2>/dev/null) || return
  _sop_git=1
  local -a lines=("${(@f)out}") ab
  local head=${${(M)lines:#\# branch.head *}#\# branch.head }
  local oid=${${(M)lines:#\# branch.oid *}#\# branch.oid }
  _sop_upstream=${${(M)lines:#\# branch.upstream *}#\# branch.upstream }
  ab=(${=${${(M)lines:#\# branch.ab *}#\# branch.ab }})
  (( $#ab == 2 )) && _sop_ahead=${ab[1]#+} _sop_behind=${ab[2]#-}
  [[ -n ${(M)lines:#[^\#]*} ]] && _sop_dirty=1
  [[ $head != '(detached)' ]] && _sop_branch=$head
  [[ $oid != '(initial)' ]] && _sop_sha=${oid[1,7]}

  # Operation in progress. A rebase detaches HEAD: take the branch name from its state.
  if [[ -d $gd/rebase-merge ]]; then
    _sop_action=REBASE
    [[ -r $gd/rebase-merge/msgnum ]] && step=$(<$gd/rebase-merge/msgnum)
    [[ -r $gd/rebase-merge/end ]] && total=$(<$gd/rebase-merge/end)
    [[ -z $_sop_branch && -r $gd/rebase-merge/head-name ]] && _sop_branch=${$(<$gd/rebase-merge/head-name)#refs/heads/}
  elif [[ -d $gd/rebase-apply ]]; then
    [[ -f $gd/rebase-apply/applying ]] && _sop_action=AM || _sop_action=REBASE
    [[ -r $gd/rebase-apply/next ]] && step=$(<$gd/rebase-apply/next)
    [[ -r $gd/rebase-apply/last ]] && total=$(<$gd/rebase-apply/last)
    [[ -z $_sop_branch && -r $gd/rebase-apply/head-name ]] && _sop_branch=${$(<$gd/rebase-apply/head-name)#refs/heads/}
  elif [[ -f $gd/MERGE_HEAD ]]; then _sop_action=MERGING
  elif [[ -f $gd/CHERRY_PICK_HEAD ]]; then _sop_action=CHERRY-PICKING
  elif [[ -f $gd/REVERT_HEAD ]]; then _sop_action=REVERTING
  elif [[ -f $gd/BISECT_LOG ]]; then _sop_action=BISECTING
  fi
  [[ -n $_sop_action && -n $step && -n $total ]] && _sop_action+=" $step/$total"
  _sop_url=$(_sop_github_url)
}

### PR lookup.
# Cache file per repo + branch: "<number> <OPEN|DRAFT|MERGED|CLOSED> <PASS|FAIL|PENDING|NONE>
# <APPROVED|CHANGES_REQUESTED|REVIEW_REQUIRED|NONE>", or empty when the branch has no PR.

_SOP_PR_JQ='
  (.statusCheckRollup // []) as $c
  | (if ($c | length) == 0 then "NONE"
     elif any($c[]; ((.conclusion // "") | IN("FAILURE", "TIMED_OUT", "CANCELLED", "ACTION_REQUIRED", "STARTUP_FAILURE"))
                    or ((.state // "") | IN("FAILURE", "ERROR"))) then "FAIL"
     elif any($c[]; ((.status // "COMPLETED") != "COMPLETED") or ((.state // "") | IN("PENDING", "EXPECTED"))) then "PENDING"
     else "PASS" end) as $ci
  | "\(.number) \(if .isDraft and .state == "OPEN" then "DRAFT" else .state end) \($ci) \(.reviewDecision // "" | if . == "" then "NONE" else . end)"'

_sop_pr_load() {
  _sop_pr=
  [[ -n $_sop_pr_file && -r $_sop_pr_file ]] && _sop_pr=$(<$_sop_pr_file)
}

# Runs in the background: $1 = branch, $2 = cache file. Network errors keep the old entry.
_sop_pr_fetch() {
  local out err=$2.$$.err
  if out=$(gh pr view "$1" --json number,state,isDraft,reviewDecision,statusCheckRollup --jq "$_SOP_PR_JQ" 2>"$err"); then
    print -r -- "$out" >| "$2.$$" && mv -f -- "$2.$$" "$2"
  elif [[ $(<"$err") == *"no pull requests found"* ]]; then
    : >| "$2"
  fi
  rm -f -- "$err"
}

# Loads the cached PR; starts a background lookup when it's stale.
_sop_pr_update() {
  _sop_pr= _sop_pr_file=
  [[ ${SOP_PROMPT_PR:-1} == 0 || -z $_sop_url || -z $_sop_branch || -z $_sop_upstream ]] && return
  (( $+commands[gh] )) || return
  local dir=${XDG_CACHE_HOME:-$HOME/.cache}/shades-of-purple/pr
  local key="${_sop_url#https://github.com/}@$_sop_branch"
  _sop_pr_file="$dir/${key//\//%}"
  _sop_pr_load
  local ttl=300 force=$_sop_pr_force
  [[ $_sop_pr == *' PENDING '* ]] && ttl=30
  local -a mtime
  if [[ -z $force ]] && zstat -A mtime +mtime -- "$_sop_pr_file" 2>/dev/null && (( EPOCHSECONDS - mtime[1] <= ttl )); then
    return
  fi
  # One lookup at a time per shell; give up on one that hangs past a minute.
  if [[ -n $_sop_fd ]]; then
    (( EPOCHSECONDS - _sop_fd_at < 60 )) && return
    zle -F $_sop_fd 2>/dev/null; exec {_sop_fd}<&- 2>/dev/null; _sop_fd=
  fi
  _sop_pr_force=
  [[ -d $dir ]] || mkdir -p -- "$dir"
  # Claim the entry so other prompts and shells don't start the same lookup.
  : >>| "$_sop_pr_file" && touch -- "$_sop_pr_file"
  if (( _sop_async )); then
    exec {_sop_fd}< <(_sop_pr_fetch "$_sop_branch" "$_sop_pr_file" 2>/dev/null; print)
    _sop_fd_at=$EPOCHSECONDS
    zle -F -w $_sop_fd _sop_pr_ready
  else
    _sop_pr_fetch "$_sop_branch" "$_sop_pr_file" </dev/null >/dev/null 2>&1 &!
  fi
}

# zle calls this when the background lookup finishes: reload and redraw the prompt.
_sop_pr_ready() {
  local fd=${1:-$_sop_fd}
  zle -F $fd 2>/dev/null
  exec {fd}<&- 2>/dev/null
  [[ $fd == $_sop_fd ]] && _sop_fd=
  _sop_pr_load
  zle reset-prompt
  zle -R
}

### Hooks.

_sop_preexec() {
  _sop_start=$EPOCHREALTIME
  [[ "$2 $3" == *(gh pr |git push)* ]] && _sop_pr_force=1
}

_sop_precmd() {
  RETVAL=$?
  # Right prompt flush with the edge. Set here because zsh resets it when TERM is assigned.
  ZLE_RPROMPT_INDENT=0
  _sop_took=
  if [[ -n $_sop_start ]]; then
    local -F secs=$(( EPOCHREALTIME - _sop_start ))
    local -i s=$secs
    _sop_start=
    if (( secs >= ${SOP_PROMPT_SLOW:-3} )); then
      if (( s >= 3600 )); then _sop_took="$((s / 3600))h$((s % 3600 / 60))m"
      elif (( s >= 60 )); then _sop_took="$((s / 60))m$((s % 60))s"
      else printf -v _sop_took '%.1fs' $secs
      fi
    fi
  fi
  _sop_jobs=${#jobstates}
  _sop_git_info
  _sop_pr_update
}

add-zsh-hook preexec _sop_preexec
# First, so it sees the exit status of the command, not of another hook.
precmd_functions=(_sop_precmd ${precmd_functions:#_sop_precmd})
[[ -o interactive ]] && zle -N _sop_pr_ready 2>/dev/null && _sop_async=1

### Prompt components.

# Status: last command failed, root, background jobs.
prompt_status() {
  local -a symbols
  [[ $RETVAL -ne 0 ]] && symbols+="%{%F{red}%}✘"
  [[ $UID -eq 0 ]] && symbols+="%{%F{yellow}%}⚡"
  (( _sop_jobs )) && symbols+="%{%F{cyan}%}⚙"
  [[ -n "$symbols" ]] && prompt_segment black default "$symbols"
}

# Context: shown for another user or over SSH.
prompt_context() {
  if [[ $USERNAME != "$DEFAULT_USER" || -n $SSH_CLIENT ]]; then
    prompt_segment black default "%(!.%{%F{yellow}%}.)❯"
  fi
}

# Dir: current working directory.
prompt_dir() {
  prompt_segment blue black '%~'
}

# Git: branch (or detached commit), dirty, ahead/behind, operation in progress.
prompt_git() {
  [[ -n $_sop_git ]] || return
  local ref ab
  if [[ -n $_sop_branch ]]; then
    ref=" ${_sop_branch//\%/%%}"
    [[ -n $_sop_url ]] && ref=$(_sop_link "$_sop_url/tree/${_sop_branch//\#/%23}" "$ref")
  else
    ref="➦ $_sop_sha"
    [[ -n $_sop_url && -n $_sop_sha ]] && ref=$(_sop_link "$_sop_url/commit/$_sop_sha" "$ref")
  fi
  [[ -n $_sop_dirty ]] && ref+='±'
  (( _sop_ahead )) && ab+="⇡$_sop_ahead"
  (( _sop_behind )) && ab+="⇣$_sop_behind"
  [[ -n $ab ]] && ref+=" $ab"
  [[ -n $_sop_action ]] && ref+=" %B$_sop_action%b"
  if [[ -n $_sop_dirty || -n $_sop_action ]]; then
    prompt_segment yellow black
  else
    prompt_segment green black
  fi
  print -rn -- "$ref"
}

# PR: dark segment, #123 in GitHub's status color, then CI and review for open PRs.
prompt_pr() {
  [[ -n $_sop_pr && -n $_sop_url ]] || return
  local -a f=(${=_sop_pr})
  [[ $f[1] == <-> ]] || return
  local color pr="$_sop_url/pull/$f[1]"
  case $f[2] in
    DRAFT) color='#8b949e' ;;
    MERGED) color='#a371f7' ;;
    CLOSED) color='#f85149' ;;
    *) color='#3fb950' ;;
  esac
  prompt_segment '#2D2B55' $color
  print -rn -- "$(_sop_link "$pr" "#$f[1]")"
  [[ $f[2] == (OPEN|DRAFT) ]] || return
  case $f[3] in
    PASS) print -rn -- " %{%F{#3fb950}%}$(_sop_link "$pr/checks" ✓)" ;;
    FAIL) print -rn -- " %{%F{#f85149}%}$(_sop_link "$pr/checks" ✗)" ;;
    PENDING) print -rn -- " %{%F{#d29922}%}$(_sop_link "$pr/checks" ●)" ;;
  esac
  case $f[4] in
    APPROVED) print -rn -- " %{%F{#3fb950}%}★" ;;
    CHANGES_REQUESTED) print -rn -- " %{%F{#f85149}%}✎" ;;
  esac
}

# Time: how long a slow command took, dim, on the right.
prompt_time() {
  [[ -n $_sop_took ]] && print -rn -- "%F{#6A6790}$_sop_took%f"
}

## Main prompt.
build_prompt() {
  prompt_status
  prompt_context
  prompt_dir
  prompt_git
  prompt_pr
  prompt_end
}

PROMPT='%{%f%b%k%}$(build_prompt) '
RPROMPT='$(prompt_time)'
