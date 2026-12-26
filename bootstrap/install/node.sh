#!/usr/bin/env bash
# install-node-xdg.sh - install fnm + Node LTS, wire npm/node to XDG dirs
set -euo pipefail

: "${XDG_DATA_HOME:=${HOME}/.local/share}"
: "${XDG_CACHE_HOME:=${HOME}/.cache}"
: "${XDG_CONFIG_HOME:=${HOME}/.config}"
: "${XDG_STATE_HOME:=${HOME}/.local/state}"

unset CDPATH
REPO_ROOT="$(
  cd "$(dirname "${BASH_SOURCE[0]}")/../.." &&
  pwd
)"

PACKAGES_FILE="${REPO_ROOT}/bootstrap/config/npm-packages.conf"
FNM_DIR="${XDG_DATA_HOME}/fnm"
export FNM_DIR

printf '%s\n' "[INFO] Installing Node tooling"

# Find a previous XDG installation even before the login files are linked.
if [[ -x $FNM_DIR/fnm ]]; then
  export PATH="$FNM_DIR:$PATH"
fi

if ! command -v fnm >/dev/null 2>&1; then
  if command -v brew >/dev/null 2>&1; then
    printf '%s\n' "[INFO] Installing fnm via Homebrew..."
    brew install fnm
  else
    printf '%s\n' "[INFO] No Homebrew - installing fnm via official installer into ${FNM_DIR}..."
    curl --disable \
      --fail \
      --silent \
      --show-error \
      --location https://fnm.vercel.app/install \
      | bash -s -- \
        --install-dir "${FNM_DIR}" \
        --skip-shell
    export PATH="${FNM_DIR}:${PATH}"
    printf '%s\n' "[WARN] Add ${FNM_DIR} to PATH in your shell config - not done automatically."
  fi
fi

command -v fnm >/dev/null 2>&1 || {
  printf '%s\n' "[ERROR] fnm still not on PATH after install. Add ${FNM_DIR} to PATH and re-run." >&2
  exit 1
}

# fnm env normally autodetects the calling shell by walking the process
# tree - that detection can fail when run non-interactively (e.g. via
# ./node.sh rather than a login/interactive shell), silently producing
# no output and leaving PATH unset. Pass --shell explicitly so this
# always works regardless of how the script is invoked.
FNM_ENV_OUTPUT="$(fnm env --shell bash)"
if [[ -z "${FNM_ENV_OUTPUT}" ]]; then
  printf '%s\n' "[ERROR] 'fnm env' produced no output - cannot continue." >&2
  exit 1
fi
eval "${FNM_ENV_OUTPUT}"

# fnm install --lts is idempotent - it no-ops if the resolved LTS version is present
fnm install --lts --use
NODE_VERSION="$(node --version)"
fnm default "$NODE_VERSION"
printf '%s\n' "[INFO] Node ${NODE_VERSION}"

# Match the global npm prefix exported by shell/environment.sh. This
# makes a first run and a rerun from a configured shell use the same bin.
unset npm_config_prefix
export NPM_CONFIG_PREFIX="${XDG_DATA_HOME}/npm"
NPM_CACHE="${XDG_CACHE_HOME}/npm"
NPM_CONFIG_DIR="${XDG_CONFIG_HOME}/npm"
NODE_STATE_DIR="${XDG_STATE_HOME}/node"

export NPM_CONFIG_CACHE="${NPM_CACHE}"
export NPM_CONFIG_USERCONFIG="${NPM_CONFIG_DIR}/npmrc"
export NODE_REPL_HISTORY="${NODE_STATE_DIR}/repl_history"

mkdir -p "$NPM_CONFIG_PREFIX" "${NPM_CACHE}" "${NPM_CONFIG_DIR}" "${NODE_STATE_DIR}"

# Fail fast with a clear message rather than an unbound-variable crash
# or a confusing error from inside the read loop below.
: "${PACKAGES_FILE:?Set PACKAGES_FILE to the path of your global-packages list}"
[ -r "${PACKAGES_FILE}" ] || {
  printf '%s\n' "[ERROR] PACKAGES_FILE '${PACKAGES_FILE}' not found or not readable." >&2
  exit 1
}

# Install global modules
while IFS= read -r package <&3 || [[ -n $package ]]; do
  package="${package#"${package%%[![:space:]]*}"}"
  package="${package%"${package##*[![:space:]]}"}"
  case "${package}" in
    ""|\#*) continue ;;
  esac

  if npm list --global --depth=0 "${package}" >/dev/null 2>&1; then
    printf '%s\n' "[OK] ${package} already installed"
  else
    printf '%s\n' "[INSTALL] ${package}"
    npm install --global --ignore-scripts "${package}"
  fi
done 3< "${PACKAGES_FILE}"

printf '%s\n' "[INFO] npm installation complete"

# vim: ft=bash ts=2 sts=2 sw=2 sr et
