# Performance profiling (uncomment to enable)
# zmodload zsh/zprof


# ------------------------------------------------------------
# Environment
# ------------------------------------------------------------

# Zsh completion cache
export ZSH_CACHE_DIR="${XDG_CACHE_HOME}/zsh"
export ZCOMPDUMP="${ZSH_CACHE_DIR}/completions/zcompdump"

# Load standard Zsh functions
autoload -Uz compaudit zmv zrecompile

# Initialize environment settings before loading plugins
if [[ -r "${ZDOTDIR}/lib/environment.zsh" ]]; then
  source "${ZDOTDIR}/lib/environment.zsh"
fi

# Load machine-specific environment settings
if [[ -r "${HOME}/.local/etc/shell/local.env" ]]; then
  source "${HOME}/.local/etc/shell/local.env"
fi


# ------------------------------------------------------------
# Shell Configuration
# ------------------------------------------------------------

# Load interactive aliases, functions, and integrations
for file in "${XDG_CONFIG_HOME}"/shell/{aliases,functions}.sh; do
  if [[ -f "${file}" && -r "${file}" ]]; then
    source "${file}"
  fi
done

unset file


# ------------------------------------------------------------
# Plugins
# ------------------------------------------------------------

# Prevent duplicate function search paths
typeset -U fpath FPATH

for plugin in direnv gpg-agent vi-mode; do
  plugin_dir="${ZDOTDIR}/plugins/${plugin}"
  plugin_file="${plugin_dir}/${plugin}.plugin.zsh"

  if [[ -f "$plugin_file" && -r "$plugin_file" ]]; then
    fpath=("$plugin_dir" "${fpath[@]}")
    source "$plugin_file"
  else
    printf 'Plugin missing or unreadable: %s\n' "$plugin_file" >&2
  fi
done

unset plugin plugin_dir plugin_file


# ------------------------------------------------------------
# Additional Configuration
# ------------------------------------------------------------

# Load remaining modules, excluding those loaded explicitly
for config_file in "${ZDOTDIR}"/lib/*.zsh(N-.); do
  case "${config_file:t}" in
    environment.zsh|ssh.zsh)
      continue
      ;;
  esac

  if [[ -r "${config_file}" ]]; then
    source "${config_file}"
  fi
done

unset config_file


# ------------------------------------------------------------
# Functions
# ------------------------------------------------------------

# Register custom functions for autoloading
if [[ -d "${ZDOTDIR}/functions" ]]; then
  for file in "${ZDOTDIR}"/functions/*(N-.); do
    autoload -Uz "${file}"
  done

  unset file
fi


# ------------------------------------------------------------
# Shell Options
# ------------------------------------------------------------

# Allow comments in interactive commands
setopt interactive_comments

# Display detailed job information
setopt long_list_jobs

# Handle combining Unicode characters
setopt combining_chars


# ------------------------------------------------------------
# ZLE
# ------------------------------------------------------------

# Prevent pasted commands from executing automatically
autoload -Uz bracketed-paste-magic
zle -N bracketed-paste bracketed-paste-magic


# ------------------------------------------------------------
# Prompt
# ------------------------------------------------------------

# Enable prompt substitutions
setopt prompt_subst

# Load the custom prompt
if [[ -d "${ZDOTDIR}/prompts" ]]; then
  fpath=("${ZDOTDIR}/prompts" "${fpath[@]}")

  autoload -Uz prompt_chaz_setup
  prompt_chaz_setup
fi

# Display the virtual environment in Vim/Neovim terminals
if [[ -v VIMRUNTIME && -v VIRTUAL_ENV ]]; then
  PS1="${VIRTUAL_ENV_PROMPT}${PS1:-}"
  export PS1
fi


# ------------------------------------------------------------
# Node.js
# ------------------------------------------------------------

# Initialize Fast Node Manager
if command -v fnm >/dev/null 2>&1; then
  eval "$(fnm env --use-on-cd)"
fi


# ------------------------------------------------------------
# Yamlfix
# ------------------------------------------------------------

# Load yamlfix shell configuration
if [[ -r "${XDG_CONFIG_HOME}/yamlfix/yamlfix" ]]; then
  source "${XDG_CONFIG_HOME}/yamlfix/yamlfix"
fi


# ------------------------------------------------------------
# SSH
# ------------------------------------------------------------

# Initialize SSH key management
if [[ -r "${ZDOTDIR}/lib/ssh.zsh" ]]; then
  source "${ZDOTDIR}/lib/ssh.zsh"
fi

# ------------------------------------------------------------
# Other
# ------------------------------------------------------------
umask 022

# Performance profiling output (uncomment to enable)
# zprof

# vim: ft=zsh ts=2 sts=2 sw=2 sr et
