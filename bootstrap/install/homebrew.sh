#!/usr/bin/env bash

set -euo pipefail
unset CDPATH
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"

case "$(uname -s)" in
  Darwin) ;;
  Linux) printf '[INFO] Skipping Homebrew on Linux.\n'; exit 0 ;;
  *) printf '[ERROR] Unsupported operating system.\n' >&2; exit 1 ;;
esac

brew_path="$(command -v brew || true)"
if [[ -z $brew_path ]]; then
  case "$(uname -m)" in
    arm64) brew_path=/opt/homebrew/bin/brew ;;
    x86_64) brew_path=/usr/local/bin/brew ;;
    *) printf '[ERROR] Unsupported architecture.\n' >&2; exit 1 ;;
  esac
fi

export HOMEBREW_NO_ANALYTICS=1
export HOMEBREW_REQUIRE_TAP_TRUST=1
if [[ ! -x $brew_path ]]; then
  printf '[INFO] Installing Homebrew\n'
  tmpdir=$(mktemp -d)
  trap 'rm -rf -- "$tmpdir"' EXIT
  curl --disable --fail --silent --show-error --location \
    --output "$tmpdir/install.sh" \
    https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh
  /bin/bash "$tmpdir/install.sh"
fi

env_setup="$("$brew_path" shellenv bash)"
eval "$env_setup"
printf '[INFO] Installing Homebrew packages\n'
"$brew_path" bundle --file="$root/brew/Brewfile"

# vim: ft=bash ts=2 sts=2 sw=2 sr et
