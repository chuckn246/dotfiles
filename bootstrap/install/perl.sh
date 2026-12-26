#!/usr/bin/env bash
# install-perl-xdg.sh - install perl + cpanm, wire local::lib to XDG dirs

set -euo pipefail

: "${XDG_DATA_HOME:=${HOME}/.local/share}"
: "${XDG_CACHE_HOME:=${HOME}/.cache}"

PERL5_BASE="${XDG_DATA_HOME}/perl5"
CPANM_HOME="${XDG_CACHE_HOME}/cpanm"

# Install perl + cpanm
if command -v brew >/dev/null 2>&1; then
  brew list perl >/dev/null 2>&1 || brew install perl
  brew list cpanminus >/dev/null 2>&1 || brew install cpanminus
elif command -v apt >/dev/null 2>&1; then
  command -v perl >/dev/null 2>&1 || { sudo apt update && sudo apt install -y perl; }
  command -v cpanm >/dev/null 2>&1 || sudo apt install -y cpanminus
else
  printf '%s\n' "[ERROR] No supported package manager found (expected brew or apt)." >&2
  exit 1
fi

mkdir -p "${PERL5_BASE}" "${CPANM_HOME}"

# Only install local::lib if it isn't already available
# Homebrew's perl bundles local::lib as a build dep, so cpanm would just
# report "up to date" and do nothing - harmless, but noisy and misleading.
# Debian/apt perl does NOT bundle it.
# `require` (not `-M`) avoids triggering import()
# side effects during the check itself.
if ! perl -I"${PERL5_BASE}/lib/perl5" -e 'require local::lib' >/dev/null 2>&1; then
  printf '%s\n' "[INFO] local::lib not found — installing via cpanm..."
  PERL_CPANM_HOME="${CPANM_HOME}" \
    cpanm --local-lib="${PERL5_BASE}" local::lib
else
  printf '%s\n' "[INFO] local::lib already available."
fi

# Bootstrap the XDG directory tree
# This is the step that actually creates lib/perl5, bin, man under
# PERL5_BASE. Must always pass =PATH explicitly - a bare -Mlocal::lib
# defaults to ~/perl5 and silently creates it, which is not what we want.
perl -I"${PERL5_BASE}/lib/perl5" -Mlocal::lib="${PERL5_BASE}" >/dev/null

printf '%s\n' "[INFO] local::lib environment bootstrapped under ${PERL5_BASE}"
find "${PERL5_BASE}" -maxdepth 2

printf '[INFO] Perl resolves to %s\n' "$(command -v perl)"

# vim: ft=bash ts=2 sts=2 sw=2 sr et
