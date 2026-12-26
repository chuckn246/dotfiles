#!/usr/bin/env bash

set -euo pipefail
unset CDPATH
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"

shell_only=0
dry_run=0
for arg in "$@"; do
  case "$arg" in
    --shell-only) shell_only=1 ;;
    --dry-run) dry_run=1 ;;
    *) printf '[ERROR] Unknown option: %s\n' "$arg" >&2; exit 2 ;;
  esac
done

if ! command -v stow >/dev/null 2>&1; then
  printf '[ERROR] GNU Stow is required, including for simulation.\n' >&2
  exit 1
fi

packages=()
add_package() {
  local name=$1
  if [[ ! $name =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.+-]*$ ]]; then
    printf '[ERROR] Invalid Stow package: %s\n' "$name" >&2
    exit 1
  fi
  if [[ ! -d $repo/$name ]]; then
    if (( shell_only )); then
      printf '[ERROR] Missing shell package: %s\n' "$name" >&2
      exit 1
    fi
    printf '[WARN] Skipping missing package: %s\n' "$name" >&2
    return 0
  fi
  packages+=("$name")
}

if (( shell_only )); then
  add_package shell
  add_package bash
  if command -v zsh >/dev/null 2>&1; then add_package zsh; fi
else
  while IFS= read -r name || [[ -n $name ]]; do
    name="${name#"${name%%[![:space:]]*}"}"
    name="${name%"${name##*[![:space:]]}"}"
    case "$name" in ''|'#'*) continue ;; esac
    add_package "$name"
  done < "$repo/bootstrap/config/stow-packages.conf"
fi

if (( ${#packages[@]} == 0 )); then
  printf '[ERROR] No Stow packages found.\n' >&2
  exit 1
fi

printf '[INFO] Stow packages: %s\n' "${packages[*]}"
args=(--dir="$repo" --target="$HOME" --no-folding --restow)
if (( dry_run )); then
  exec stow --simulate --verbose=1 "${args[@]}" "${packages[@]}"
fi

# Keep the existing backup behavior for regular files only. Never move
# directories, links, or a file reached through a linked parent directory.
backup_dir=''
moved=()
restore_on_failure() {
  local result=$? rel
  if (( result != 0 && ${#moved[@]} > 0 )); then
    for rel in "${moved[@]}"; do
      if [[ ! -e $HOME/$rel && ! -L $HOME/$rel && -f $backup_dir/$rel ]]; then
        printf '[WARN] Restoring %s\n' "$HOME/$rel" >&2
        mv "$backup_dir/$rel" "$HOME/$rel" || printf '[ERROR] Check %s\n' "$backup_dir/$rel" >&2
      fi
    done
  fi
}
trap restore_on_failure EXIT

backup_conflict() {
  local rel=$1 target dest package parent
  case "$rel" in
    ''|/*|..|../*|*/..|*/../*|.dotfiles-backup/*) return 0 ;;
  esac
  target="$HOME/$rel"
  [[ -f $target && ! -L $target ]] || return 0
  parent=${target%/*}
  while [[ $parent != "$HOME" && -n $parent ]]; do
    [[ ! -L $parent ]] || return 0
    parent=${parent%/*}
  done
  for package in "${packages[@]}"; do
    [[ -f $repo/$package/$rel ]] || continue
    if [[ -z $backup_dir ]]; then
      if [[ -L $HOME/.dotfiles-backup ]]; then
        printf '[ERROR] Backup root is a symlink.\n' >&2
        exit 1
      fi
      mkdir -p -m 0700 "$HOME/.dotfiles-backup"
      backup_dir=$(mktemp -d "$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S).XXXXXX")
    fi
    dest="$backup_dir/$rel"
    mkdir -p "${dest%/*}"
    printf '[WARN] Backing up %s -> %s\n' "$target" "$dest"
    moved+=("$rel")
    mv "$target" "$dest"
    return 0
  done
}

# A single simulation covers all packages before any link changes.
if ! report=$(LC_ALL=C stow --simulate "${args[@]}" "${packages[@]}" 2>&1); then
  while IFS= read -r line; do
    if [[ $line =~ existing\ target\ (.+)\ since\ neither\ a\ link\ nor\ a\ directory ]]; then
      backup_conflict "${BASH_REMATCH[1]}"
    fi
  done <<< "$report"
  if [[ -z $backup_dir ]]; then
    printf '%s\n' "$report" >&2
    exit 1
  fi
fi

stow "${args[@]}" "${packages[@]}"

# vim: ft=bash ts=2 sts=2 sw=2 sr et
