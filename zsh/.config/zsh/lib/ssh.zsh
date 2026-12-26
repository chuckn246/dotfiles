# Skip remote sessions and shells without an agent socket.
[[ -z $SSH_CONNECTION && -n $SSH_AUTH_SOCK ]] || return 0
(( $+commands[ssh-add] )) || return 0

# Success means keys are already loaded. Status 2 means no agent.
if ssh-add -l >/dev/null 2>&1; then
  return 0
else
  [[ $? == 1 ]] || return 0
fi

case $OSTYPE in
  darwin*)
    ssh-add --apple-load-keychain 2>/dev/null
    ;;
  linux*)
    # Optional Zsh array in ~/.local/etc/shell/local.env, for example
    # SSH_ADD_KEYS=("$HOME/.ssh/id_ed25519")
    if (( ${#SSH_ADD_KEYS[@]} )) && [[ -t 0 ]]; then
      ssh-add "${SSH_ADD_KEYS[@]}"
    fi
    ;;
esac

# vim: ft=zsh ts=2 sts=2 sw=2 sr et
