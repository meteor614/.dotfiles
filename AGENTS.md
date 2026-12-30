# AGENTS.md

## Scope
- This repository is a personal dotfiles repo. Prefer minimal, reversible edits that preserve how files in this repo map into `$HOME`.
- Assume changes will be deployed by symlink, not copied. Renames and path moves are operational changes, not cosmetic ones.

## Repository Layout
- Top-level dotfiles such as `.zshrc` and `.bashrc` are linked into `~/` by `setup.sh`.
- `.gitconfig` is the one top-level exception: it is **not** symlinked. `setup.sh` keeps a machine-local `~/.gitconfig` that pulls the repo file in via `[include]`, with machine identity after the include so it wins (git resolves symlinks on write, which would otherwise dirty tracked content). Layering via `$XDG_CONFIG_HOME/git/config` is not an option. Full details: README “目录结构” and `setup_gitconfig`.
- `.config/*` is generally linked into `~/.config/*` automatically.
- `.config/nvim` is a special case. `setup.sh` bootstraps a LazyVim starter tree in `~/.config/nvim` and only links `.config/nvim/lua/config` and `.config/nvim/lua/plugins` from this repo.
- `.zshrc` and `.bashrc` are shared shell entrypoints for both local and remote hosts. Optional tool init such as `starship`, `atuin`, and lazy `mise`/`nvm` loading should remain conditional so shells still start cleanly when a tool is absent.
- Shell startup flow:
  - `.zshenv` is intentionally tiny and is sourced by every zsh invocation; keep only pure environment/PATH exports there.
  - `.zshrc` owns zsh framework-level setup: fpath, compinit, zsh plugins, zsh init caching, and final `$HOME/bin` priority.
  - `.config/shell/common.sh` holds bash+zsh shared environment, aliases, runtime manager activation, tool init caches, and cross-shell helpers. Keep it POSIX-ish.
  - `.zshrc.local` is for zsh-only interactive UX: keymaps, local aliases/functions, SSH multiplexer autostart, and machine/user conveniences.
  - `.bashrc` is for bash-only prompt, PATH helpers, completions, and bash-specific hooks such as bash-preexec/Atuin.
- Node is managed via `mise` in this environment (fallback: `nvm`). Prefer `mise` for runtime versions and do not reintroduce Homebrew `node` as a required dependency.
- `.config/mise/config.toml` declares default runtime versions (node/python/go). `setup.sh` runs `mise install --yes` to ensure they're present. `not_found_auto_install = false` means missing shims do **not** trigger silent installs — runtimes are only installed via explicit `mise install`.
- WSL is treated as a first-class Linux target: `apt` + Homebrew on Linux (Linuxbrew, `brew_formulae_linux`) + direct user-level fonts (font casks are never used on Linux); generic Debian/Synology boxes stay on apt/Entware/releases, and `DOTFILES_INSTALL_LINUXBREW=0` opts WSL out of Linuxbrew.
- Regular files (`-type f`) directly under `bin/` are linked into `~/bin/` (subdirectories like `__pycache__/` are ignored); `tmuxinator/` is linked to `~/.tmuxinator`.
- noctty (Windows terminal) is handled specially: `noctty/config.ghostty` is **copied** (not symlinked) to `%LOCALAPPDATA%\noctty\config.ghostty`, and noctty's terminfo is compiled into `~/.terminfo` (WSL `TERM=xterm-ghostty`). Both no-op off Windows/WSL; `DOTFILES_NOCTTY_DIR` overrides the app folder; `check` reports drift and `init`/`repair` syncs. Details: README “目录结构”.
- `.tmux.conf` is a self-contained tmux config linked to `~/.tmux.conf`; there are currently no submodules in this repo — keep it that way unless the user asks otherwise.
- This repo is a `jj` workspace. Use `jj` for all commits, branch moves, and pushes — e.g. `jj commit -m …`, `jj bookmark set master -r @-`, `jj git push`. Do **not** run `git commit` / `git push` directly: `jj` will reset the working copy parent on its next invocation, and stray git operations land you in detached-HEAD with commits that aren't on any jj-tracked branch. Reading via `git log` / `git diff` is fine — `jj` commits stay git-compatible.
- After every `jj git fetch`, always follow up by rebasing the working copy onto the updated bookmark (e.g. `jj rebase -d master`) so local work sits on top of the latest remote state. If the rebase reports conflicts, resolve them by editing the conflicted files to remove conflict markers, then run `jj squash` to move the resolution into the conflicted commit. Never leave the working copy stale after a fetch.

## Editing Guidelines
- Keep filenames and directory structure stable unless the user explicitly asks for a relocation.
- Prefer small targeted edits. Do not reformat unrelated personal config just to normalize style.
- Preserve commented-out blocks unless the user asks to remove them. Many of them document optional tools, alternate setup paths, or historical decisions.
- Match the existing interpreter and style of each script. This repo uses a mix of `bash`, `sh`, Lua, TOML, YAML, JSON, and tool-specific config formats.
- Prefer capability checks and existing fallback patterns over assuming a single machine layout. This repo is used across heterogeneous local and remote environments.
- Prefer local overlay files over vendored content when both exist. Example: put zsh interactive tweaks in `.zshrc.local` rather than rewriting `.zshrc`.
- Multiplexer stance: tuios 是日常主力（agent sidebar + 可脚本化 pane）。herdr 降为兼容复用器 / agent 状态集成层（tuios 会向每个 pane 注入 herdr 兼容环境供其 hook 使用），zellij 与 tmux 保留作为远程 SSH / 嵌套兼容场景。编辑 tmux 配置直接改自包含的 `.tmux.conf`（已无子模块）；动 `.config/tuios/config.toml` 前先读 `TUIOS.md`（该文件由 tuios 写回）。
- Do not add secrets, tokens, private keys, or machine-specific absolute paths unless the user explicitly requests that.
- The package and git mirror choices in `setup.sh` are intentional. Do not switch them to other mirrors or default upstreams unless asked.
- Node setup uses `mise` (fallback `nvm`) or `npm`/`corepack`, never Homebrew `node`.

## High-Risk Operations
- Do not run `setup.sh` without explicit user approval. It writes into `$HOME`, creates symlinks, clones repos, moves existing Neovim trees aside to bootstrap LazyVim, rewrites Homebrew remotes, installs packages, and uses the network.
- Do not run `bin/update_all.sh` without explicit user approval. It updates system/language packages and plugins and may run privileged commands.
- `setup.sh` runs in `init|check|repair|prune` modes; only `check` is read-only. `repair` backs up and rewrites mismatched links under `$HOME`, and materializes `~/.gitconfig` (or prepends the repo `[include]` to an existing one). `prune` deletes links that point into this repo but whose source no longer exists (plus stale `*.zwc`), and rotates old `*.bak.<stamp>` backups (keeping `DOTFILES_BACKUP_KEEP` per path, default 3; directory and `~/.gitconfig` backups are left alone); it never touches links that resolve outside the repo, and `~/.gitconfig` is a regular file so it is never pruned.
- Retired configs have no source in this repo; their leftover links in `$HOME` are expected to disappear on the next `setup.sh prune` — deliberate cleanup, not lost configuration. Full list: README “退役配置清单”.
- Do not perform remote `ssh` provisioning or host changes without explicit user approval. Installing packages, changing login shells, touching remote dotfiles, or modifying local/remote `~/.ssh` state are all high-impact operations.
- Avoid GUI tools, interactive installers, and login-shell side effects unless the user explicitly wants them.

## Validation
- After editing shell scripts, prefer syntax-only checks such as `bash -n setup.sh`, `bash -n bin/update_all.sh`, or `sh -n <script>`.
- After editing shell dotfiles, use non-executing syntax checks when available, for example `zsh -n .zshrc`.
- For app configs such as Neovim, tmux, Ghostty, Karabiner, tuios, zellij, and herdr, only run low-risk non-interactive validation that is already available locally.
- If a change affects symlink behavior or install flow, read the relevant `setup.sh` branch and verify the target path logic directly.
- If validation would require network access, package installation, or writing outside the repo, stop and ask before proceeding.

## Delivery Notes
- In summaries, call out any expected side effects on `$HOME`, remote hosts, shell startup behavior, package managers, or external services.
