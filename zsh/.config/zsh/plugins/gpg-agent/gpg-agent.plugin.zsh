# GnuPG reads the current terminal from the environment for each request.
[[ -n $TTY ]] && export GPG_TTY="$TTY"

# SSH agents share a terminal across tabs. Run this in an older tab if
# a GnuPG-backed SSH passphrase prompt appears on the wrong terminal.
gpg-refresh-tty() {
  [[ -n $TTY ]] || return 1
  export GPG_TTY="$TTY"
  command gpg-connect-agent updatestartuptty /bye >/dev/null
}

# Only GnuPG's SSH support needs a startup TTY update. Leave forwarded
# sockets and the normal macOS SSH agent alone.
() {
  (( $+commands[gpgconf] && $+commands[gpg-connect-agent] )) || return 0
  [[ -n $SSH_CONNECTION && -n $SSH_AUTH_SOCK ]] && return 0

  local enabled socket
  enabled=$(command gpgconf --list-options gpg-agent 2>/dev/null |
    awk -F: '$1 == "enable-ssh-support" { print $10 }')
  [[ $enabled == 1 ]] || return 0

  socket=$(command gpgconf --list-dirs agent-ssh-socket 2>/dev/null) || return 0
  [[ -n $socket ]] || return 0
  gpg-refresh-tty 2>/dev/null || return 0
  if [[ ${gnupg_SSH_AUTH_SOCK_by:-0} != $$ ]]; then
    unset SSH_AGENT_PID
    export SSH_AUTH_SOCK="$socket"
  fi
}
