#!/usr/bin/env bash

set -euo pipefail

tmpdir=''
cleanup() {
  if [[ -n $tmpdir ]]; then rm -rf -- "$tmpdir"; fi
}
trap cleanup EXIT

install_podman_macos() {
  local arch pkg release asset url expected actual
  case "$(uname -m)" in
    arm64) arch=arm64 ;;
    x86_64) arch=amd64 ;;
    *) printf '[ERROR] Unsupported architecture.\n' >&2; return 1 ;;
  esac

  # Resolve the URL and digest from a single release, even if latest changes.
  pkg="podman-installer-macos-${arch}.pkg"
  release=$(curl --disable --fail --silent --show-error --location \
    https://api.github.com/repos/containers/podman/releases/latest)
  if ! asset=$(jq -er --arg name "$pkg" '
    .assets[] | select(.name == $name) |
    [.browser_download_url, .digest] | @tsv' <<< "$release"); then
    printf '[ERROR] Cannot find %s in the current release.\n' "$pkg" >&2
    return 1
  fi
  IFS=$'\t' read -r url expected <<< "$asset"
  if [[ $url != https://github.com/containers/podman/releases/download/*/"$pkg" ||
        ! $expected =~ ^sha256:[[:xdigit:]]{64}$ ]]; then
    printf '[ERROR] Missing or invalid package metadata for %s.\n' "$pkg" >&2
    return 1
  fi

  tmpdir=$(mktemp -d)
  curl --disable --fail --silent --show-error --location --output "$tmpdir/$pkg" "$url"
  actual=$(shasum -a 256 "$tmpdir/$pkg")
  if [[ ${actual%% *} != "${expected#sha256:}" ]]; then
    printf '[ERROR] SHA-256 mismatch for %s.\n' "$pkg" >&2
    return 1
  fi
  sudo installer -pkg "$tmpdir/$pkg" -target /
  export PATH="/opt/podman/bin:$PATH"

  if ! podman machine inspect podman-machine-default >/dev/null 2>&1; then
    podman machine init podman-machine-default
  fi

  podman machine start
  podman machine ssh podman-machine-default \
    "rpm-ostree install vim --assumeyes --idempotent"
  podman machine ssh podman-machine-default \
    '
    grep -qxF "set -o vi" ~/.bashrc ||
    printf "\nset -o vi\n" >> ~/.bashrc
    '
}

install_podman_linux() {
  # Linux runs podman natively against the kernel - there's no VM to
  # init/start/ssh into, so none of the macOS "podman machine" logic
  # applies here. uidmap + slirp4netns are typical prerequisites for
  # rootless podman (user namespace mapping, rootless networking) -
  # without them, `podman run` as a non-root user commonly fails on
  # a confusing namespace error the first time it's used.
  printf '[INFO] Installing Podman via apt...\n'
  sudo apt-get update
  sudo apt-get install -y --no-install-recommends podman uidmap slirp4netns
}

if command -v podman >/dev/null 2>&1; then
    printf '[INFO] Podman already installed!\n'
    exit 0
fi

read -r -p 'Install and initialize Podman? [y/N] ' choice || exit 1
case "$choice" in
  y|Y|yes|YES) ;;
  *) printf '[INFO] Skipping Podman.\n'; exit 0 ;;
esac

os_name="$(uname -s)"
case "$os_name" in
  Darwin) required_cmds=(curl jq shasum sudo installer) ;;
  Linux) required_cmds=(sudo apt-get) ;;
  *) printf '[ERROR] Unsupported operating system: %s\n' "$os_name" >&2; exit 1 ;;
esac

for cmd in "${required_cmds[@]}"; do
  if ! command -v "${cmd}" >/dev/null; then
    printf '[ERROR] Missing dependency: %s\n' "${cmd}" >&2
    exit 1
  fi
done

if [[ $os_name == Darwin ]]; then
  install_podman_macos
else
  install_podman_linux
fi

podman --version

# vim: ft=bash ts=2 sts=2 sw=2 sr et
