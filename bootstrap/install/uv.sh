#!/usr/bin/env bash

set -euo pipefail
unset CDPATH
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
tools_conf="$root/config/uv-tools.conf"

export UV_INSTALL_DIR="${XDG_BIN_HOME:-$HOME/.local/bin}"
export UV_TOOL_BIN_DIR="$UV_INSTALL_DIR"
export UV_TOOL_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/uv/tools"
export UV_NO_MODIFY_PATH=1
export PATH="$UV_INSTALL_DIR:$PATH"

if [[ ! -r $tools_conf ]]; then
  printf '[ERROR] Cannot read %s\n' "$tools_conf" >&2
  exit 1
fi

if ! command -v uv >/dev/null 2>&1; then
  printf '[INFO] Installing uv\n'
  curl --disable --silent --show-error --fail --location \
    https://astral.sh/uv/install.sh | sh -s --
fi

uv --version
# A separate descriptor keeps a tool from consuming the remaining list.
while IFS= read -r tool <&3 || [[ -n $tool ]]; do
  tool="${tool#"${tool%%[![:space:]]*}"}"
  tool="${tool%"${tool##*[![:space:]]}"}"
  case "$tool" in ''|'#'*) continue ;; esac
  printf '[INFO] Installing %s\n' "$tool"
  uv tool install "$tool"
done 3< "$tools_conf"

# vim: ft=bash ts=2 sts=2 sw=2 sr et
