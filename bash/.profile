# Login environment shared with POSIX shells. Keep Bash syntax in .bashrc.
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"

if [ -r "${XDG_CONFIG_HOME}/shell/homebrew.sh" ]; then
  . "${XDG_CONFIG_HOME}/shell/homebrew.sh"
fi
if [ -r "${XDG_CONFIG_HOME}/shell/environment.sh" ]; then
  . "${XDG_CONFIG_HOME}/shell/environment.sh"
fi

path_prepend() {
  [ -d "${1}" ] || return 0
  case ":${PATH-}:" in
    *":${1}:"*) ;;
    *) PATH="${1}${PATH:+:$PATH}" ;;
  esac
}

path_append() {
  [ -d "${1}" ] || return 0
  case ":${PATH-}:" in
    *":${1}:"*) ;;
    *) PATH="${PATH:+${PATH}:}${1}" ;;
  esac
}

path_append "${XDG_DATA_HOME}/npm/bin"
if [ -n "${FNM_DIR:-}" ] && ! command -v brew >/dev/null 2>&1; then
  path_append "${FNM_DIR}"
fi
export PATH

# Only evaluate successful local::lib output. Perl is optional.
if command -v perl >/dev/null 2>&1 &&
   _perl_env=$(perl -I"${XDG_DATA_HOME}/perl5/lib/perl5" \
     -Mlocal::lib="${XDG_DATA_HOME}/perl5" 2>/dev/null); then
  eval "${_perl_env}"
fi
unset _perl_env

if ! command -v ssh-askpass >/dev/null 2>&1; then
  export SSH_ASKPASS_REQUIRE=never
fi

# vim: ft=sh ts=2 sts=2 sw=2 sr et
