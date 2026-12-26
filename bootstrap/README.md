# Bootstrap

Run these scripts as the account that will own the dotfiles. Start from the repository root. The bootstrap never changes your login shell.

## Shell setup

With Bash and GNU Stow already installed, preview the links first.

```bash
./bootstrap/bootstrap.sh --shell-only --dry-run
./bootstrap/bootstrap.sh --shell-only
```

This links the shell and bash packages and includes zsh if it is on PATH. It creates the corresponding history directories under XDG_STATE_HOME (default ~/.local/state) with mode 0700 for new directories. Existing permissions are left alone. The script skips workstation directories, Homebrew installation, developer tools and other Stow packages. It leaves previously installed links for other packages in place.

A preview requires GNU Stow and runs it in simulation mode. It does not run installers, create directories or move conflicts. A reported conflict can give the preview a nonzero exit status. Inspect the affected files before continuing.

## Full workstation setup

```bash
./bootstrap/bootstrap.sh --dry-run
./bootstrap/bootstrap.sh
```

The default run creates directories, installs Homebrew and Brewfile packages on macOS, then runs the Go, Node, Perl, Rust, Ruby and uv installers. Rust runs before Ruby so ruby-build can find the compiler. The last step processes the complete configured Stow list, including zsh. The preview prints installer names and simulates Stow. It cannot predict package upgrades, downloads or installer prompts.

Review the scripts before running them. A full install needs Git, curl, internet access and administrator access for some tools. On macOS install the Xcode command line tools. A live first run can install Stow through Homebrew. For a preview, install Stow first. On Debian or Ubuntu the individual installers assume existing prerequisites including sudo, jq, curl, git, tar, unzip, CA certificates and GNU Stow. The full run can upgrade software, change runtime defaults and ask to replace an existing Go installation.

Podman remains a separate, interactive step. Run `./bootstrap/install/podman.sh` only if you want to install and initialize it. The macOS step requires jq, curl, shasum and installer, and configures a Podman machine. It skips an already available Podman executable.

## Stow and existing files

The repository is the Stow directory and HOME is the target. Stow runs with --no-folding and --restow. The standalone `./bootstrap/install/stow.sh` accepts the same two flags when you only want to manage links.

When Stow reports a recognized conflict with an existing regular file, the live script moves it to a unique directory beneath ~/.dotfiles-backup/, preserving the relative path. Inspect the log for the exact location. It skips automatic moves for directories, links and paths beneath linked parent directories. Unknown conflicts may require manual review. If linking fails after backups, the script tries to restore each saved file whose target is still absent. Check the backup directory and any remaining links after an error. The full installation has no global rollback.

## Configuration

| Path relative to bootstrap/ | Purpose |
| --- | --- |
| config/home-directories.conf | Additional workstation directories relative to HOME |
| config/stow-packages.conf | Workstation Stow packages |
| config/npm-packages.conf | Global npm packages |
| config/uv-tools.conf | uv tools |
| brew/Brewfile | Homebrew formulae, casks and taps |

Use one entry per line in the .conf files. Blank lines and full-line comments starting with # are ignored. Keep package names aligned with the directories in the repository. A missing workstation package produces a warning. A missing required shell package stops shell-only setup.

Open a fresh login shell afterward. Check the paths for the commands you use. Shell startup files control PATH beyond the installer process.
