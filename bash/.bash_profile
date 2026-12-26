export SHELL_NAME=bash
export SHELL_VERSION="${BASH_VERSION}"

if [[ -r "${HOME}/.profile" ]]; then
. "${HOME}/.profile"
fi

if [[ $- == *i* && -r "${HOME}/.bashrc" ]]; then
. "${HOME}/.bashrc"
fi

# vim: ft=bash ts=2 sts=2 sw=2 sr et
