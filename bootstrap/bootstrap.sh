#!/usr/bin/env bash

set -euo pipefail
unset CDPATH
root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

shell_only=0
dry_run=0
for arg in "$@"; do
  case "$arg" in
    --shell-only) shell_only=1 ;;
    --dry-run) dry_run=1 ;;
    -h|--help)
      printf '%s\n' 'Usage: bootstrap.sh [--shell-only] [--dry-run]' \
        '  --shell-only  Link shell and bash, plus zsh when installed. No installers.' \
        '  --dry-run     Show directory and installer plans and simulate Stow.'
      exit 0 ;;
    *) printf '[ERROR] Unknown option: %s\n' "$arg" >&2; exit 2 ;;
  esac
done

# A fresh terminal might not have loaded Homebrew yet.
load_brew() {
  local brew_path env_setup
  if [[ $(uname -s) == Darwin ]]; then
    brew_path="$(command -v brew || true)"
    if [[ -z $brew_path ]]; then
      case "$(uname -m)" in
        arm64) brew_path=/opt/homebrew/bin/brew ;;
        x86_64) brew_path=/usr/local/bin/brew ;;
      esac
    fi
    if [[ -x ${brew_path:-} ]]; then
      if (( shell_only || dry_run )); then
        export PATH="${brew_path%/*}:$PATH"
      else
        env_setup="$("$brew_path" shellenv bash)"
        eval "$env_setup"
      fi
    fi
  fi
}

make_dir() {
  local target=$1 mode=${2:-0750}
  if [[ -d $target ]]; then return 0; fi
  printf '[INFO] Create %s (%s)\n' "$target" "$mode"
  if (( ! dry_run )); then
    mkdir -p -m "$mode" "$target"
  fi
}

run_installer() {
  printf '[INFO] Installer: %s\n' "$1"
  if (( ! dry_run )); then
    "$root/install/$1.sh"
  fi
}

if (( ! shell_only )); then
  while IFS= read -r directory || [[ -n $directory ]]; do
    directory="${directory#"${directory%%[![:space:]]*}"}"
    directory="${directory%"${directory##*[![:space:]]}"}"
    case "$directory" in
      ''|'#'*) continue ;;
      /*|..|../*|*/..|*/../*) printf '[ERROR] Unsafe home path: %s\n' "$directory" >&2; exit 1 ;;
    esac
    make_dir "$HOME/$directory"
  done < "$root/config/home-directories.conf"
  run_installer homebrew
fi

# Each installer is a child process. Import brew's environment here too.
load_brew
state_home="${XDG_STATE_HOME:-$HOME/.local/state}"
make_dir "$state_home/bash" 0700
if (( ! shell_only )) || command -v zsh >/dev/null 2>&1; then
  make_dir "$state_home/zsh" 0700
fi

if (( ! shell_only )); then
  for tool in go node perl rust ruby uv; do
    run_installer "$tool"
  done
fi

"$root/install/stow.sh" "$@"

# vim: ft=bash ts=2 sts=2 sw=2 sr et
