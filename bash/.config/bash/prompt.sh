# Prefer a helper already loaded by bash-completion.
if ! declare -F __git_ps1 >/dev/null && command -v git >/dev/null 2>&1; then
  for git_prompt in \
    "${HOMEBREW_PREFIX:-/opt/homebrew}/etc/bash_completion.d/git-prompt.sh" \
    /usr/local/etc/bash_completion.d/git-prompt.sh \
    /usr/share/git/completion/git-prompt.sh \
    /usr/lib/git-core/git-sh-prompt
  do
    if [[ -f ${git_prompt} && -r ${git_prompt} ]]; then
      . "${git_prompt}"
      declare -F __git_ps1 >/dev/null && break
    fi
  done
  unset git_prompt
fi

# Keep Readline's nonprinting markers around terminal escapes.
c_reset='' c_user='' c_host='' c_path='' c_git=''
if [[ -t 1 ]] && command -v tput >/dev/null 2>&1 &&
   [[ $(tput colors 2>/dev/null) -ge 8 ]]; then
  c_reset='\[\e[0m\]'
  c_user='\[\e[1;34m\]'
  c_host='\[\e[1;34m\]'
  c_path='\[\e[1;33m\]'
  c_git='\[\e[1;35m\]'
  [[ ${EUID} == 0 ]] && c_user='\[\e[1;31m\]'
  [[ -n ${SSH_CONNECTION:-} ]] && c_host='\[\e[1;33m\]'
fi

PS1=''
case "${TERM:-}" in
  xterm*|rxvt*|screen*|tmux*)
    [[ -t 1 ]] && PS1='\[\e]0;\u@\h: \w\a\]'
    ;;
esac

PS1+="${c_user}[\u${c_reset}@${c_host}\h${c_reset}:${c_path}\W${c_reset}]"
if declare -F __git_ps1 >/dev/null && command -v git >/dev/null 2>&1; then
  # Git prompt settings consumed by __git_ps1
  # shellcheck disable=SC2034
  {
    GIT_PS1_SHOWDIRTYSTATE=1
    GIT_PS1_SHOWUNTRACKEDFILES=1
    GIT_PS1_SHOWUPSTREAM="auto verbose"
    GIT_PS1_STATESEPARATOR=""
    unset GIT_PS1_SHOWSTASHSTATE
  }

  chaz_git_prompt() {
    local info ahead behind
    local suffix='[|]u(=|([+][0-9]+)?(-[0-9]+)?)$'

    info=$(__git_ps1 '%s')
    [[ -n $info ]] || return 0

    # Format upstream counts like our Zsh prompt.
    if [[ $info =~ $suffix ]]; then
      info=${info%"${BASH_REMATCH[0]}"}
      ahead=${BASH_REMATCH[2]}
      behind=${BASH_REMATCH[3]}

      [[ -n $ahead ]] && info+=" $ahead"
      [[ -n $ahead && -n $behind ]] && info+="/"
      [[ -n $behind ]] && info+=" $behind"
    fi

    printf '(%s)' "$info"
  }

  PS1+="${c_git}\$(chaz_git_prompt)${c_reset}"
fi
PS1+='\$ '

unset c_reset c_user c_host c_path c_git

# vim: ft=bash ts=2 sts=2 sw=2 sr et
