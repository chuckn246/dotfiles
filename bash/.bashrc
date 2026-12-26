# Interactive shells only, including Bash launched from Zsh.
[[ $- == *i* ]] || return 0

export SHELL_NAME=bash
export SHELL_VERSION="${BASH_VERSION}"

# Bash history
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

case ${HISTFILE-} in
  "$HOME/.bash_history"|"${XDG_STATE_HOME}/zsh/history")
    HISTFILE="${XDG_STATE_HOME}/bash/history"
    [[ -d ${HISTFILE%/*} ]] || mkdir -p -m 700 "${HISTFILE%/*}"
    ;;
esac

HISTCONTROL=ignoreboth
HISTSIZE=10000
HISTFILESIZE=20000
HISTTIMEFORMAT='%F %H:%M: '
shopt -s histappend

# A direct non-login shell may not have inherited the shared environment.
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-${HOME}/.config}"
if [[ -z ${XDG_DATA_HOME:-} || -z ${XDG_STATE_HOME:-} ]] &&
   [[ -r "$XDG_CONFIG_HOME/shell/environment.sh" ]]; then
  . "${XDG_CONFIG_HOME}/shell/environment.sh"
fi

set -o vi
shopt -s checkwinsize
shopt -s globstar 2>/dev/null || true
umask 022

if [[ -t 0 ]]; then
  GPG_TTY=$(tty)
  export GPG_TTY
  stty -ixon
fi

# Keep the shared color palette unless a personal .dircolors overrides it.
if command -v dircolors >/dev/null 2>&1; then
  if [[ -r "${HOME}/.dircolors" ]]; then
    eval "$(dircolors -b "${HOME}/.dircolors")"
  elif [[ -z ${LS_COLORS:-} ]]; then
    eval "$(dircolors -b)"
  fi
fi

if ! shopt -oq posix; then
  if [[ -z ${BASH_COMPLETION_VERSINFO[0]:-} ]]; then
    for completion in \
      /etc/bash_completion \
      /usr/share/bash-completion/bash_completion \
      /usr/local/etc/profile.d/bash_completion.sh \
      /usr/local/share/bash-completion/bash_completion \
      /opt/homebrew/etc/profile.d/bash_completion.sh \
      /opt/homebrew/share/bash-completion/bash_completion
    do
      if [[ -f ${completion} && -r ${completion} ]]; then
        . "${completion}"
        break
      fi
    done
    unset completion
  fi

  if command -v aws_completer >/dev/null 2>&1; then
    complete -C aws_completer aws
  fi
  if command -v bao >/dev/null 2>&1; then
    complete -C bao bao
  fi
  if command -v terraform >/dev/null 2>&1; then
    complete -o nospace -C terraform terraform tf
  fi
  if command -v terragrunt >/dev/null 2>&1; then
    complete -o nospace -C terragrunt terragrunt tg
  fi

  if command -v fzf >/dev/null 2>&1; then
    for script in key-bindings.bash completion.bash; do
      for dir in "${HOMEBREW_PREFIX:-/opt/homebrew}/opt/fzf/shell" \
                 /usr/local/opt/fzf/shell /usr/share/doc/fzf/examples /usr/share/fzf; do
        if [[ -r "${dir}/${script}" ]]; then
          . "${dir}/${script}"
          break
        fi
      done
    done
    unset script dir
  fi
fi

# Load shared interactive settings and the prompt before local overrides.
for file in "${XDG_CONFIG_HOME}"/shell/{aliases,functions}.sh \
            "${XDG_CONFIG_HOME}/bash/prompt.sh" "${HOME}"/.bashrc.d/*; do
  if [[ -f ${file} && -r ${file} ]]; then
    . "${file}"
  fi
done
unset file

# Opt in from .bashrc.d if this machine uses the local loadkeys helper.
if [[ ${BASH_LOADKEYS:-0} == 1 && -t 0 && -z ${SSH_CONNECTION:-} &&
      -x "${HOME}/.local/bin/loadkeys" ]]; then
  "${HOME}/.local/bin/loadkeys"
fi

# vim: ft=bash ts=2 sts=2 sw=2 sr et
