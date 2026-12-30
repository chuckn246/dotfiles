# Neovim Configuration

Personal Neovim configuration written in Lua and managed with [lazy.nvim](https://github.com/folke/lazy.nvim).

Designed to provide a lightweight, terminal-focused editing environment while preserving familiar Vim functionality and keybindings.

## Requirements

- Neovim 0.12+
- Git
- Additional dependencies as required by individual plugins

## Installation

Clone the repository and symlink the configuration directory to `~/.config/nvim`.

Start Neovim:

```sh
nvim
```

lazy.nvim will bootstrap automatically and install the configured plugins. Additional external dependencies must be installed separately.

## Structure

| Path | Description |
| --- | --- |
| `init.lua` | Main configuration entry point |
| `lua/config/` | Editor configuration and settings |
| `lua/plugins/` | Plugin definitions |
| `after/ftplugin/` | Filetype-specific configuration |
| `lazy-lock.json` | Plugin version lockfile |

## Notes

- Configuration is independent of traditional Vim.
- Plugin versions are tracked through lazy.nvim.

## Markdown Wiki Integration

Custom Markdown navigation and linking utilities implemented in
[markdown-wiki.lua](.config/nvim/plugin/markdown-wiki.lua).

- Fuzzy page searching by title and filename.
- Automatic relative Markdown link generation.
- Heading selection and linking.
- Visual selection link insertion.
- New page templates.
- Support for Zensical, MkDocs, Obsidian and standalone Markdown
  collections.

Requires Neovim 0.11+ and fzf with its Vim integration.
Marksman and render-markdown.nvim are optional.

| Mapping | Action |
| --- | --- |
| `<leader>mf` | Find page |
| `<leader>mi` | Insert page link |
| `<leader>mh` | Insert heading link |
| `<leader>mn` | Create page |
| `<leader>um` | Toggle Markdown rendering |

Create an empty `.wiki-root` file to enable wiki functionality
in an arbitrary Markdown directory.
