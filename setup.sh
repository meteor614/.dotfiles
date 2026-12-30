#!/bin/bash

set -euo pipefail

begin=$(date "+%s")
os=$(uname | tr '[:upper:]' '[:lower:]')
script_path="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"

MODE="init"
BOOTSTRAP_NVIM=0
DRY_RUN=0
ONLY_SECTIONS=""
CHECK_FAILED=0
release_failed_tools=()
BACKUP_SUFFIX="$(date "+%Y%m%d%H%M%S")"

brew_formulae=(
    clang-format cloc cmake coreutils cpulimit cscope
    ctags curl fd ffmpeg findutils fontconfig freetype fzf gawk git git-lfs global
    gnu-getopt gnutls go gotags htop icdiff jq jsoncpp lua luajit luarocks mycli
    neovim ninja numpy oniguruma openssl@3 pandoc parallel perl protobuf
    pstree psutils python@3.14 readline ripgrep rtags rtmpdump ruby snappy sqlite
    starship swig telnet tig tmux tmux-xpanes tmuxinator tmuxinator-completion
    tree vnstat watch wget xz yarn yarn-completion yazi zellij zsh cppman
    bat reattach-to-user-namespace eza lazygit procs dust direnv rust atuin tuios bookokrat
    imagemagick bottom sd broot choose glow zoxide ouch mise topgrade jj ast-grep yq duf git-delta pipx shellcheck
    carapace
)
brew_casks=(
    font-hack-nerd-font
    font-fira-code
    font-sarasa-gothic
)

# WSL mirrors the macOS brew path via Homebrew on Linux (Linuxbrew). The
# formula list stays short on purpose: apt/releases already cover the distro
# packages above, and it only needs the macOS tools that have neither an apt
# package nor a release install. Names without a Linux bottle (e.g.
# reattach-to-user-namespace, yarn, telnet) are omitted so `brew install` never
# aborts the whole setup run. Fonts are NOT installed through casks on Linux:
# Homebrew's cask JSON bakes in the macOS ~/Library/Fonts target, so the WSL
# font path installs them directly into ~/.local/share/fonts instead.
# rtags stays macOS-only: it drags in a multi-GB LLVM toolchain that is not
# worth it just for a ctags helper on WSL.
# fzf is the deliberate exception: apt does ship it, but Debian's 0.6x is far
# behind current fzf (--walker/--scheme, --zsh/--bash shell integration), and
# the shell config sources key-bindings from whichever fzf is on PATH. Taking it
# from Linuxbrew keeps WSL on the same version as macOS; install_apt_packages
# skips apt's copy so only one fzf exists (see apt_pkg_owned_by_brew).
brew_formulae_linux=(
    fzf gotags rust
)

# Debian/Ubuntu: distro packages, the Linux counterpart to brew_formulae.
# Only names that exist in the distro repos belong here; anything newer or
# unpackaged stays in linux_release_tools below. Synology DSM has neither apt
# nor passwordless sudo, so it keeps using entware_packages + releases.
# Two Rust tools ship under a distro-renamed binary (bat -> batcat, fd ->
# fdfind); install_apt_packages links the upstream names into ~/.local/bin.
apt_packages=(
    zsh git git-lfs curl wget unzip zip xz-utils ca-certificates gnupg
    build-essential cmake ninja-build pkg-config clang-format universal-ctags
    global cscope swig protobuf-compiler cloc cpulimit icdiff
    libssl-dev libreadline-dev libjsoncpp-dev libonig-dev libsnappy-dev gnutls-bin
    lua5.1 luajit luarocks gettext rtmpdump psutils
    ripgrep fd-find fzf bat eza zoxide direnv sd tmuxinator
    tmux htop tree ncdu psmisc procps parallel tig vnstat telnet pv
    jq gawk perl pandoc sqlite3 imagemagick ffmpeg
    python3-pip python3-venv pipx ruby ruby-dev shellcheck
    duf file p7zip-full
    fontconfig fonts-firacode fonts-hack-ttf
)

# Linux/Synology: tools we install from GitHub release tarballs into ~/bin/.
# Synology DSM has no brew and no sudo; Entware (/opt/bin) and synocli already
# provide eza, fzf, zoxide, bat, rg, fd, btop, procs, sd — those are skipped.
# Format: <name>|<api_repo>|<download_url>|<bin_path_inside_archive>
# Use {VER} to interpolate the latest tag stripped of the leading 'v'; {TAG} keeps the leading 'v'.
# Use {LINUX_ARCH} and tool-specific aliases for GitHub asset architectures selected by uname -m.
# Integrity: starship/atuin/carapace/lazygit/zellij ship official checksums and
# are verified before install (see checksum_url_for); the rest are installed
# unverified because upstream publishes no digests — adding a tool here with
# checksum assets only requires extending checksum_url_for.
linux_release_tools=(
    "topgrade|topgrade-rs/topgrade|https://github.com/topgrade-rs/topgrade/releases/download/{TAG}/topgrade-{TAG}-{LINUX_ARCH}-unknown-linux-musl.tar.gz|topgrade"
    "starship|starship/starship|https://github.com/starship/starship/releases/download/{TAG}/starship-{LINUX_ARCH}-unknown-linux-musl.tar.gz|starship"
    "zoxide|ajeetdsouza/zoxide|https://github.com/ajeetdsouza/zoxide/releases/download/{TAG}/zoxide-{VER}-{LINUX_ARCH}-unknown-linux-musl.tar.gz|zoxide"
    "atuin|atuinsh/atuin|https://github.com/atuinsh/atuin/releases/download/{TAG}/atuin-{LINUX_ARCH}-unknown-linux-musl.tar.gz|atuin-{LINUX_ARCH}-unknown-linux-musl/atuin"
    "lazygit|jesseduffield/lazygit|https://github.com/jesseduffield/lazygit/releases/download/{TAG}/lazygit_{VER}_Linux_{LINUX_ARCH_LAZYGIT}.tar.gz|lazygit"
    "delta|dandavison/delta|https://github.com/dandavison/delta/releases/download/{TAG}/delta-{TAG}-{LINUX_ARCH}-unknown-linux-musl.tar.gz|delta-{TAG}-{LINUX_ARCH}-unknown-linux-musl/delta"
    "dust|bootandy/dust|https://github.com/bootandy/dust/releases/download/{TAG}/dust-{TAG}-{LINUX_ARCH}-unknown-linux-musl.tar.gz|dust-{TAG}-{LINUX_ARCH}-unknown-linux-musl/dust"
    "hyperfine|sharkdp/hyperfine|https://github.com/sharkdp/hyperfine/releases/download/{TAG}/hyperfine-{TAG}-{LINUX_ARCH}-unknown-linux-musl.tar.gz|hyperfine-{TAG}-{LINUX_ARCH}-unknown-linux-musl/hyperfine"
    "gitui|extrawurst/gitui|https://github.com/extrawurst/gitui/releases/download/{TAG}/gitui-linux-{LINUX_ARCH}.tar.gz|gitui"
    "fastfetch|fastfetch-cli/fastfetch|https://github.com/fastfetch-cli/fastfetch/releases/download/{TAG}/fastfetch-linux-{LINUX_ARCH_FASTFETCH}.tar.gz|fastfetch-linux-{LINUX_ARCH_FASTFETCH}/usr/bin/fastfetch"
    "zellij|zellij-org/zellij|https://github.com/zellij-org/zellij/releases/download/{TAG}/zellij-{LINUX_ARCH}-unknown-linux-musl.tar.gz|zellij"
    "yazi|sxyazi/yazi|https://github.com/sxyazi/yazi/releases/download/{TAG}/yazi-{LINUX_ARCH}-unknown-linux-musl.zip|yazi-{LINUX_ARCH}-unknown-linux-musl/yazi"
    "jj|jj-vcs/jj|https://github.com/jj-vcs/jj/releases/download/{TAG}/jj-{TAG}-{LINUX_ARCH}-unknown-linux-musl.tar.gz|jj"
    "mise|jdx/mise|https://github.com/jdx/mise/releases/download/{TAG}/mise-{TAG}-linux-{LINUX_ARCH_MISE}.tar.gz|mise/bin/mise"
    "tuios|Gaurav-Gosain/tuios|https://github.com/Gaurav-Gosain/tuios/releases/download/{TAG}/tuios_{VER}_Linux_{LINUX_ARCH_ARM64}.tar.gz|tuios"
    "herdr|herdrdev/herdr|https://github.com/herdrdev/herdr/releases/download/{TAG}/herdr-linux-{LINUX_ARCH}|herdr"
    "ouch|ouch-org/ouch|https://github.com/ouch-org/ouch/releases/download/{TAG}/ouch-{LINUX_ARCH}-unknown-linux-musl.tar.gz|ouch-{LINUX_ARCH}-unknown-linux-musl/ouch"
    "procs|dalance/procs|https://github.com/dalance/procs/releases/download/{TAG}/procs-v{VER}-{LINUX_ARCH}-linux.zip|procs"
    "broot|Canop/broot|https://github.com/Canop/broot/releases/download/{TAG}/broot_{VER}.zip|{LINUX_ARCH}-unknown-linux-musl/broot"
    "choose|theryangeary/choose|https://github.com/theryangeary/choose/releases/download/{TAG}/choose-{LINUX_ARCH}-unknown-linux-gnu|choose"
    "glow|charmbracelet/glow|https://github.com/charmbracelet/glow/releases/download/{TAG}/glow_{VER}_Linux_{LINUX_ARCH_ARM64}.tar.gz|glow_{VER}_Linux_{LINUX_ARCH_ARM64}/glow"
    "btm|ClementTsang/bottom|https://github.com/ClementTsang/bottom/releases/download/{TAG}/bottom_{LINUX_ARCH}-unknown-linux-gnu.tar.gz|btm"
    "ast-grep|ast-grep/ast-grep|https://github.com/ast-grep/ast-grep/releases/download/{TAG}/app-{LINUX_ARCH}-unknown-linux-gnu.zip|ast-grep"
    "yq|mikefarah/yq|https://github.com/mikefarah/yq/releases/download/{TAG}/yq_linux_{LINUX_ARCH_AMD64_ARM64}.tar.gz|yq_linux_{LINUX_ARCH_AMD64_ARM64}"
    "bookokrat|bugzmanov/bookokrat|https://github.com/bugzmanov/bookokrat/releases/download/{TAG}/bookokrat-{TAG}-{LINUX_ARCH}-unknown-linux-gnu.tar.gz|bookokrat"
    # Completion multiplexer for bash/zsh/fish. ~21MB archive whose root holds
    # the single `carapace` binary (plus LICENSE/README). Upstream repo moved to
    # the carapace-sh org; the old rsteube/* path only redirects.
    "carapace|carapace-sh/carapace-bin|https://github.com/carapace-sh/carapace-bin/releases/download/{TAG}/carapace-bin_{VER}_linux_{LINUX_ARCH_AMD64_ARM64}.tar.gz|carapace"
)

# Entware packages available on Synology DSM via /opt/bin/opkg.
# These are kept small — anything tricky comes from linux_release_tools above.
entware_packages=(
    eza fzf fd zoxide
)

# GitHub release downloads from this NAS occasionally hit SSL timeouts; first
# try a mirror, then fall back to direct. Override via DOTFILES_GH_MIRROR=...
# (set to empty string to disable the mirror entirely).
GH_MIRROR_DEFAULT="https://gh-proxy.com/"

background_pids=()
# Newline-delimited list (NAS ships bash 3.2; `local -a` is unsupported there).
_temp_dirs=""

red() { printf '\033[31m%s\033[0m\n' "$1"; }
yellow() { printf '\033[33m%s\033[0m\n' "$1"; }
command_exists() { command -v "$1" >/dev/null 2>&1; }
ensure_dir() {
    [ -d "$1" ] && return 0
    # check mode is strictly read-only; a missing parent dir is already
    # reported by ensure_link as a missing link.
    [ "$MODE" = "check" ] && return 0
    if [ "$DRY_RUN" = "1" ]; then
        yellow "[dry-run] would create dir $1"
        return 0
    fi
    mkdir -p "$1"
}

register_temp_dir() { _temp_dirs="${_temp_dirs}${1}
"; }
remove_temp_dir() {
    _temp_dirs=$(printf '%s\n' "$_temp_dirs" | grep -Fxv "$1" || true)
}

cleanup_temp_dirs() {
    local d
    [ -n "$_temp_dirs" ] || return 0
    while IFS= read -r d; do
        [ -n "$d" ] && [ -d "$d" ] && rm -rf -- "$d"
    done < <(printf '%s\n' "$_temp_dirs")
    _temp_dirs=""
}

# Kill still-running tracked background jobs and drop temp dirs on any exit,
# including Ctrl-C mid-install. EXIT fires after an INT/TERM trap exits, so
# one handler is enough.
_dotfiles_cleanup_on_exit() {
    local _pid
    for _pid in ${background_pids[@]+"${background_pids[@]}"}; do
        kill "$_pid" 2>/dev/null || true
    done
    cleanup_temp_dirs
}
setup_exit_trap() {
    trap 'exit 130' INT
    trap 'exit 143' TERM
    trap _dotfiles_cleanup_on_exit EXIT
}

usage() {
    cat <<'EOF'
Usage: setup.sh [init|check|repair|prune] [--bootstrap-nvim] [--dry-run] [--only SECTION]

Commands:
  init            Create missing links and install missing dependencies (default)
  check           Report missing/mismatched links without writing changes
  repair          Backup/repair links and merge managed config only.
                  Does not install packages or prune links.
                  Also materializes ~/.gitconfig (a local file including the
                  repo's shared .gitconfig) and adds the [include] to an
                  existing ~/.gitconfig that lacks it.
  prune           Remove stale links under the managed roots that point back into
                  this repo but whose source no longer exists (and stale *.zwc),
                  and rotate old backups (keep DOTFILES_BACKUP_KEEP per path).
                  Honors --only: prune runs when its sections are selected
                  (stale *.zwc and backup rotation belong to the links section).

Flags:
  --bootstrap-nvim
                  Explicitly adopt LazyVim starter in ~/.config/nvim (init only)

  --dry-run       Print what would be done without executing any installs.
                  Links are still checked (read-only) but never created.
                  Combine with --only to preview a subset of sections.

  --only SECTION  Run only the named section(s). Comma-separated list.
                  Note: --only does not pull in dependencies. To install packages
                  on a fresh machine you usually need `--only runtimes,packages`
                  (and `herdr` / `tuios` also need the `links` section first).
                  Set DOTFILES_RELEASES_REFRESH=1 to make the releases section
                  refresh installed binaries that are older than the latest
                  release instead of only filling in missing ones (this is what
                  update_all.sh runs).
                  Available sections:
                    links      — dotfile symlinks (top-level, .config, bin) + ~/.gitconfig + noctty config/terminfo
                    nvim       — Neovim / LazyVim bootstrap
                    brew       — Homebrew formulae/casks (macOS + WSL/Linuxbrew)
                    apt        — Debian/Ubuntu packages + Neovim      (Linux only)
                    entware    — Entware opkg packages              (Linux/Synology)
                    releases   — GitHub release binaries → ~/bin   (Linux/Synology)
                    fonts      — Nerd Font + Sarasa Mono SC        (WSL)
                    runtimes   — mise install + nvm default node
                    mirrors    — Homebrew/apt + package manager mirrors
                    packages   — npm/pip/gem language packages
                    zsh        — zsh plugin clones
                    herdr      — herdr agent integrations
                    tuios      — tuios agent integrations

Environment:
  DOTFILES_GIT_NAME / DOTFILES_GIT_EMAIL
                  Identity written into a newly created ~/.gitconfig. The
                  shared layer carries no identity (only user.useConfigOnly).
  DOTFILES_BACKUP_KEEP
                  Backups kept per original path by `prune` (default 3).
EOF
}

# Valid section names for --only
VALID_SECTIONS="links nvim brew apt entware releases fonts runtimes mirrors packages zsh herdr tuios"

section_requested() {
    # With no --only filter, every section runs.
    [ -z "$ONLY_SECTIONS" ] && return 0
    printf '%s\n' "$ONLY_SECTIONS" | tr ',' '\n' | grep -qx "$1"
}

parse_args() {
    while [ "$#" -gt 0 ]; do
        case "$1" in
            init)
                MODE="init"
                ;;
            check|--check)
                MODE="check"
                ;;
            repair|--repair|--force)
                MODE="repair"
                ;;
            prune|--prune)
                MODE="prune"
                ;;
            --bootstrap-nvim)
                BOOTSTRAP_NVIM=1
                ;;
            --dry-run)
                DRY_RUN=1
                ;;
            --only)
                shift
                [ "$#" -gt 0 ] || { red "--only requires a section name"; usage; exit 1; }
                ONLY_SECTIONS="$1"
                # Validate section names early so typos fail fast.
                local sec
                for sec in $(printf '%s\n' "$ONLY_SECTIONS" | tr ',' ' '); do
                    if ! printf '%s\n' $VALID_SECTIONS | grep -qx "$sec"; then
                        red "Unknown section: $sec (valid: $VALID_SECTIONS)"
                        exit 1
                    fi
                done
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                red "Unknown argument: $1"
                usage
                exit 1
                ;;
        esac
        shift
    done
}

# ---------------------------------------------------------------------------
# track_background — run a command in the background and remember its PID
# ---------------------------------------------------------------------------
track_background() {
    "$@" &
    background_pids+=("$!")
}
setup_exit_trap

linux_release_arch() {
    case "$(uname -m)" in
        x86_64|amd64) printf '%s\n' x86_64 ;;
        aarch64|arm64) printf '%s\n' aarch64 ;;
        *) return 1 ;;
    esac
}

# x86_64 / arm64 — lazygit, tuios, glow.
linux_release_arch_arm64() {
    case "$(uname -m)" in
        x86_64|amd64) printf '%s\n' x86_64 ;;
        aarch64|arm64) printf '%s\n' arm64 ;;
        *) return 1 ;;
    esac
}

# amd64 / arm64 — yq naming.
linux_release_arch_amd64_arm64() {
    case "$(uname -m)" in
        x86_64|amd64) printf '%s\n' amd64 ;;
        aarch64|arm64) printf '%s\n' arm64 ;;
        *) return 1 ;;
    esac
}

linux_release_arch_fastfetch() {
    case "$(uname -m)" in
        x86_64|amd64) printf '%s\n' amd64 ;;
        aarch64|arm64) printf '%s\n' aarch64 ;;
        *) return 1 ;;
    esac
}

# mise names its assets linux-x64 / linux-arm64.
linux_release_arch_mise() {
    case "$(uname -m)" in
        x86_64|amd64) printf '%s\n' x64 ;;
        aarch64|arm64) printf '%s\n' arm64 ;;
        *) return 1 ;;
    esac
}

wait_for_background_jobs() {
    local pid
    local status=0

    if [ "${#background_pids[@]}" -eq 0 ]; then
        return 0
    fi

    for pid in "${background_pids[@]}"; do
        if ! wait "$pid"; then
            status=1
        fi
    done

    return "$status"
}

backup_existing_path() {
    local path=$1
    local backup="${path}.bak.${BACKUP_SUFFIX}"
    local index=1

    while [ -e "$backup" ] || [ -L "$backup" ]; do
        backup="${path}.bak.${BACKUP_SUFFIX}.${index}"
        index=$((index + 1))
    done

    mv "$path" "$backup"
    yellow "backup $path -> $backup"
}

mark_check_failure() {
    CHECK_FAILED=1
}

# ---------------------------------------------------------------------------
# resolve_path — canonicalize a path, tolerating a missing final component
# (e.g. a dangling symlink). Uses `readlink -f` where available (GNU coreutils
# and macOS 12.3+); otherwise chases the link manually.
# ---------------------------------------------------------------------------
resolve_path() {
    local out p dir base

    out=$(readlink -f "$1" 2>/dev/null) || true
    if [ -n "$out" ]; then
        printf '%s\n' "$out"
        return 0
    fi

    p=$1
    while [ -L "$p" ]; do
        base=$(readlink "$p" 2>/dev/null || true)
        [ -n "$base" ] || break
        case "$base" in
            /*) p=$base ;;
            *) p="$(dirname -- "$p")/$base" ;;
        esac
    done

    dir=$(dirname -- "$p")
    base=$(basename -- "$p")
    if [ -d "$dir" ]; then
        printf '%s/%s\n' "$(cd -P -- "$dir" && pwd)" "$base"
    else
        printf '%s\n' "$p"
    fi
}

ensure_directory_target() {
    local dst=$1

    if [ -d "$dst" ] && [ ! -L "$dst" ]; then
        return 0
    fi

    case "$MODE" in
        check)
            yellow "check: directory mismatch $dst"
            mark_check_failure
            return 1
            ;;
        repair)
            if [ "$DRY_RUN" = "1" ]; then
                yellow "[dry-run] would backup and recreate directory $dst"
                return 1
            fi
            if [ -e "$dst" ] || [ -L "$dst" ]; then
                backup_existing_path "$dst"
            fi
            mkdir -p "$dst"
            ;;
        *)
            if [ -e "$dst" ] || [ -L "$dst" ]; then
                echo "skip $dst (exists)"
                return 1
            fi
            if [ "$DRY_RUN" = "1" ]; then
                yellow "[dry-run] would create directory $dst"
                return 1
            fi
            mkdir -p "$dst"
            ;;
    esac
}

ensure_link() {
    local src=$1
    local dst=$2

    if [ -L "$dst" ]; then
        local current
        current=$(readlink "$dst" 2>/dev/null || true)
        if [ "$current" = "$src" ]; then
            return 0
        fi
        # Accept an equivalent path too: a relative link, or one that only
        # differs because a parent directory is itself a symlink (e.g.
        # /etc vs /private/etc on macOS). Compare canonicalized targets.
        if [ -n "$current" ] && \
           [ "$(resolve_path "$dst")" = "$(resolve_path "$src")" ]; then
            return 0
        fi
    fi

    if [ "$MODE" = "check" ]; then
        if [ -e "$dst" ] || [ -L "$dst" ]; then
            yellow "check: link mismatch $dst -> $src"
        else
            yellow "check: missing link $dst -> $src"
        fi
        mark_check_failure
        return 0
    fi

    if [ -e "$dst" ] || [ -L "$dst" ]; then
        if [ "$DRY_RUN" = "1" ]; then
            yellow "[dry-run] would skip $dst (exists, not linked)"
            return 0
        elif [ "$MODE" = "repair" ]; then
            backup_existing_path "$dst"
        else
            echo "skip $dst (exists)"
            return 0
        fi
    elif [ "$DRY_RUN" = "1" ]; then
        [ -d "$(dirname "$dst")" ] \
            || yellow "[dry-run] would create dir $(dirname "$dst")"
        yellow "[dry-run] would link $dst -> $src"
        return 0
    fi

    ensure_dir "$(dirname "$dst")"
    ln -s "$src" "$dst"
}

ensure_git_clone() {
    local repo=$1
    local dst=$2
    shift 2

    # A dangling symlink passes neither -e nor -d, but `git clone` still
    # refuses the path — drop it first (unless this is a --dry-run), then treat
    # as missing.
    if [ -L "$dst" ] && [ ! -e "$dst" ]; then
        if [ "$DRY_RUN" = "1" ]; then
            yellow "[dry-run] would remove dangling link $dst"
        else
            rm -f -- "$dst"
        fi
    fi

    if [ -e "$dst" ]; then
        echo "skip $dst (exists)"
        return 0
    fi

    if [ "$DRY_RUN" = "1" ]; then
        yellow "[dry-run] would clone $repo -> $dst"
        return 0
    fi

    ensure_dir "$(dirname "$dst")"
    git clone "$@" "$repo" "$dst"
}

# ---------------------------------------------------------------------------
# Stale-link / stale-artifact pruning
#
# `check`/`repair` only look at the links setup.sh would (re)create, so they
# never notice links left behind by *removed* config entries. These helpers
# scan the managed roots for:
#   * dangling symlinks whose target lives inside this repo, and
#   * *.zwc files that are older than the file they were compiled from.
# ---------------------------------------------------------------------------

# Roots/pruning depth managed by setup.sh — "<root>\t<maxdepth>". Depth is
# relative to the root (1 = immediate children). Only links that resolve into
# this repo are ever touched, so unrelated user links are safe.
managed_scan_specs() {
    printf '%s\t1\n' "$HOME"
    printf '%s\t2\n' "$HOME/.config"
    printf '%s\t1\n' "$HOME/bin"
    printf '%s\t2\n' "$HOME/.vim"
    # Agent-CLI config dirs that setup.sh used to link; retired entries stay
    # here so their leftover links are still pruned.
    printf '%s\t3\n' "$HOME/.pi"
    printf '%s\t2\n' "$HOME/.reasonix"
    printf '%s\t2\n' "$HOME/.codebuddy"
    printf '%s\t2\n' "$HOME/.claude-internal"
}

# find_managed_links — NUL-separated list of candidate symlinks.
find_managed_links() {
    local root depth
    while IFS="$(printf '\t')" read -r root depth; do
        [ -n "$root" ] && [ -d "$root" ] || continue
        find "$root" -maxdepth "$depth" -mindepth 1 -type l -print0 2>/dev/null
    done < <(managed_scan_specs)
}

# is_repo_dangling_link <link> — true when <link> is a broken symlink that
# points (lexically) into this repository.
is_repo_dangling_link() {
    local link=$1 target

    [ -L "$link" ] || return 1
    [ -e "$link" ] && return 1           # resolves fine — not dangling

    target=$(readlink "$link" 2>/dev/null || true)
    [ -n "$target" ] || return 1
    case "$target" in
        /*) ;;
        *) target="$(dirname -- "$link")/$target" ;;
    esac
    target=$(resolve_path "$target")

    case "$target" in
        "$script_path"/*) return 0 ;;
        *) return 1 ;;
    esac
}

# report_dangling_links — print repo-owned dangling links (check mode).
report_dangling_links() {
    local link found=0

    while IFS= read -r -d '' link; do
        if is_repo_dangling_link "$link"; then
            yellow "check: dangling link $link -> $(readlink "$link")"
            found=1
        fi
    done < <(find_managed_links)

    [ "$found" -eq 1 ] && mark_check_failure
    return 0
}

# prune_stale_zwc — remove *.zwc that is older than the file it was compiled
# from (zsh compdump, or a sourced rc file). A stale compiled dump is always
# regenerable, so removing it is safe; a *.zwc with no sibling source is left
# alone. Honors $DRY_RUN.
prune_stale_zwc() {
    local zwc src root

    for root in "$HOME" "$HOME/bin" "$HOME/.config" \
                "$HOME/.zsh_cache" "${ZSH_CACHE_DIR:-$HOME/.zsh_cache}"; do
        [ -n "$root" ] && [ -d "$root" ] || continue
        while IFS= read -r -d '' zwc; do
            src=${zwc%.zwc}
            [ -f "$src" ] || continue
            [ "$zwc" -ot "$src" ] || continue
            if [ "$DRY_RUN" = "1" ]; then
                yellow "[dry-run] would remove stale $zwc (older than $src)"
            else
                rm -f -- "$zwc"
                yellow "prune: removed stale $zwc (older than $src)"
            fi
        done < <(find "$root" -maxdepth 1 -mindepth 1 -name '*.zwc' -print0 2>/dev/null)
    done
}

# prune_old_backups — keep only the newest DOTFILES_BACKUP_KEEP backups per
# original path. backup_existing_path() names them <path>.bak.<14-digit-stamp>
# (plus .<n> on a stamp collision); the fixed-width stamp sorts chronologically.
# Only regular files and symlinks are considered: a directory backup (e.g. a
# whole ~/.config/nvim tree) is user data and is left for manual cleanup, as are
# ~/.gitconfig backups (machine-local state, see AGENTS.md). Honors $DRY_RUN;
# only ever called in prune mode.
prune_old_backups() {
    local keep=${DOTFILES_BACKUP_KEEP:-3}
    local root depth base item candidates

    case "$keep" in
        ''|*[!0-9]*) keep=3 ;;
    esac

    candidates=$(
        while IFS="$(printf '\t')" read -r root depth; do
            [ -n "$root" ] && [ -d "$root" ] || continue
            find "$root" -maxdepth "$depth" -mindepth 1 \
                \( -type f -o -type l \) -name '*.bak.*' -print 2>/dev/null
        done < <(managed_scan_specs) \
            | grep -E '\.bak\.[0-9]{14}(\.[0-9]+)?$'
    ) || true

    [ -n "$candidates" ] || return 0

    printf '%s\n' "$candidates" \
        | sed -E 's/\.bak\.[0-9]{14}(\.[0-9]+)?$//' | sort -u \
        | while IFS= read -r base; do
            [ -n "$base" ] || continue
            printf '%s\n' "$candidates" | while IFS= read -r item; do
                case "$item" in
                    "$base.bak."*) printf '%s\n' "$item" ;;
                esac
            done | sort -r | tail -n "+$((10#$keep + 1))" \
                | while IFS= read -r item; do
                    [ -n "$item" ] || continue
                    case "$item" in
                        "$HOME/.gitconfig.bak."*) continue ;;
                    esac
                    if [ "$DRY_RUN" = "1" ]; then
                        yellow "[dry-run] would remove old backup $item"
                    else
                        rm -f -- "$item"
                        yellow "prune: removed old backup $item"
                    fi
                done
        done
}

# prune_managed_links — delete repo-owned dangling links, stale *.zwc, and
# rotate old backups. Honors $DRY_RUN.
prune_managed_links() {
    local link removed=0

    while IFS= read -r -d '' link; do
        if is_repo_dangling_link "$link"; then
            if [ "$DRY_RUN" = "1" ]; then
                yellow "[dry-run] would remove dangling link $link"
            else
                rm -f -- "$link"
                yellow "prune: removed dangling link $link"
            fi
            removed=$((removed + 1))
        fi
    done < <(find_managed_links)

    prune_stale_zwc
    prune_old_backups

    if [ "$removed" -eq 0 ]; then
        echo 'prune: no dangling links found'
    fi
    return 0
}

load_nvm_default_node() {
    local nvm_dir="${NVM_DIR:-$HOME/.nvm}"

    # Mise manages runtimes — if it's available, sync its env into this shell.
    # Use hook-env (one-shot env sync) rather than activate, which installs
    # precmd/chpwd hooks intended for interactive rc files and is a no-op
    # in a non-sourced setup script.
    if command -v mise >/dev/null 2>&1; then
        eval "$(mise hook-env -s bash 2>/dev/null)" || true
        return 0
    fi

    [ -s "$nvm_dir/nvm.sh" ] || return 0

    export NVM_DIR="$nvm_dir"
    # shellcheck disable=SC1090
    . "$NVM_DIR/nvm.sh"
    nvm use default >/dev/null 2>&1 || true
}

init_submodules() {
    # 本仓库目前没有子模块；保留这段逻辑是为了将来重新引入子模块时
    # 不用再改调用方。
    [ -f "${script_path}/.gitmodules" ] || return 0

    # Skip when every registered submodule already has a matching checkout
    # (status lines starting with "-" or "+" mean uninitialized/out-of-sync).
    local status
    status=$(git -C "${script_path}" submodule status 2>/dev/null || true)
    if [ -n "$status" ] && ! printf '%s\n' "$status" | grep -qE '^[-+]'; then
        echo 'skip submodules (already initialized)'
        return 0
    fi

    red 'Init submodules...'
    (
        cd "${script_path}"
        git submodule update --init --recursive
    )
    yellow 'Init submodules finish.'
}

# Top-level dotfiles deployed to $HOME. This is an explicit allow-list on
# purpose: the old `find -name ".*" ! -name …` blacklist linked *whatever*
# hidden file happened to appear in the repo root, so one stray `.netrc`,
# `.aws/`, or `.api_key_env` copied into the tree would be deployed to $HOME on
# the next `init`. Add new top-level dotfiles here.
#
# Not listed on purpose:
#   .gitignore                              — repo metadata
#   .ripgreprc, .envrc                      — project-local, consumed in place
#   .tmux.conf                              — 自包含 tmux 配置（无子模块）
#   .pi/, .reasonix/                        — 目录内的文件按各自 section 单独链接
#                                             (see link_pi_config etc.)
#   .jj/                                    — jj workspace metadata
#   .gitconfig                              — shared git layer, pulled in by an
#                                             [include] from the machine-local
#                                             ~/.gitconfig (setup_gitconfig).
#                                             Never symlinked: git resolves the
#                                             link when it writes, so
#                                             `git config --global …`,
#                                             `git lfs install`, and credential
#                                             helpers would rewrite it in-repo.
#   *.zwc                                   — compiled rc artifacts, never deployed
top_level_dotfiles=(
    .bash_profile
    .bashrc
    .clang-format
    .condarc
    .editorconfig
    .gdbinit
    .gitignore_global
    .tigrc
    .tmux.conf
    .zshenv
    .zshrc
    .zshrc.local
)

link_top_level_dotfiles() {
    red 'Init dotfiles...'
    local name
    for name in "${top_level_dotfiles[@]}"; do
        if [ ! -e "$script_path/$name" ] && [ ! -L "$script_path/$name" ]; then
            yellow "warn: $name listed in top_level_dotfiles but missing from the repo"
            continue
        fi
        ensure_link "$script_path/$name" "$HOME/$name"
    done

    # Anything else hidden at the top level is deliberately not deployed; say so
    # (init only) instead of dropping it silently the way a blacklist would.
    if [ "$MODE" = "init" ] && [ "$DRY_RUN" != "1" ]; then
        local entry base known
        while IFS= read -r -d '' entry; do
            base=$(basename "$entry")
            known=0
            for name in "${top_level_dotfiles[@]}"; do
                [ "$name" = "$base" ] && { known=1; break; }
            done
            [ "$known" -eq 1 ] && continue
            case "$base" in
                .git|.jj|.gitmodules|.gitignore|.ripgreprc|.envrc|.gitconfig|*.zwc) continue ;;
            esac
            [ -d "$entry" ] && [ ! -L "$entry" ] && continue
            yellow "note: $base is not in top_level_dotfiles; not linked to \$HOME"
        done < <(find "$script_path" -maxdepth 1 -mindepth 1 -name ".*" -print0)
    fi

    yellow 'Init dotfiles finish.'
}

# ---------------------------------------------------------------------------
# setup_gitconfig — ~/.gitconfig is a machine-local file, never a symlink.
#
# `git config --global …` (also `git lfs install`, `gh auth setup-git`, and
# credential helpers) resolves a symlink before writing, so linking
# ~/.gitconfig at this repo meant every such write landed in tracked content:
# the working copy went dirty and each host fought the others over identity.
# Instead:
#
#   ~/.gitconfig  →  [include] path = <repo>/.gitconfig   (shared base layer)
#                    + this host's user.name/user.email (wins, comes later)
#
# The shared layer deliberately carries no identity (only user.useConfigOnly),
# so machine identity never ends up in tracked content. setup_gitconfig copies
# the identity git can already see into the local file; DOTFILES_GIT_NAME /
# DOTFILES_GIT_EMAIL can supply it on a brand-new machine.
#
# git expands [include] in place and the last value wins, so machine-local
# identity/credentials override the shared defaults without touching the repo.
# Layering through $XDG_CONFIG_HOME/git/config is not an option: git reads that
# file only when ~/.gitconfig does not exist.
# ---------------------------------------------------------------------------
gitconfig_include_block() {
    printf '%s\n' \
        '# Machine-local git config. The shared layer lives in the dotfiles repo and is' \
        '# pulled in by [include] below; anything set here (or with `git config' \
        '# --global …`) overrides it and stays on this machine.' \
        '[include]'
    printf '\tpath = %s\n' "${script_path}/.gitconfig"
}

# gitconfig_append_identity <file> <name> <email> — append a machine-local
# [user] block below the [include] so it wins over the shared layer. The shared
# .gitconfig carries useConfigOnly but no identity, so a host with neither value
# cannot commit; warn instead of silently creating a broken ~/.gitconfig.
gitconfig_append_identity() {
    local file=$1 name=$2 email=$3
    if [ -z "$name" ] && [ -z "$email" ]; then
        yellow "warn: no git identity found; set it with 'git config --global user.name/user.email' (or DOTFILES_GIT_NAME / DOTFILES_GIT_EMAIL)"
        return 0
    fi
    {
        printf '[user]\n'
        if [ -n "$name" ]; then printf '\tname = %s\n' "$name"; fi
        if [ -n "$email" ]; then printf '\temail = %s\n' "$email"; fi
    } >> "$file"
}

# expand_include_path <value> <dir-of-including-file> — apply git's rules for
# include.path: leading ~/ is $HOME, relative paths are relative to the file
# that contains the include.
gitconfig_expand_include_path() {
    local p=$1
    local base=$2
    case "$p" in
        "~"|"~/") p="$HOME" ;;
        "~/"*) p="${HOME}/${p#\~/}" ;;
        /*) ;;
        *) p="${base}/${p}" ;;
    esac
    printf '%s\n' "$p"
}

# gitconfig_includes_repo <file> — true when <file> includes this repo's shared
# layer. Compares resolved paths, so `~/…`, relative, and absolute spellings and
# a symlinked parent directory all match.
gitconfig_includes_repo() {
    local file=$1
    local src values value expanded

    [ -f "$file" ] || return 1
    src=$(resolve_path "${script_path}/.gitconfig")

    if command_exists git; then
        values=$(git config --file "$file" --get-all include.path 2>/dev/null || true)
    else
        values=$(grep -Eo '^[[:space:]]*path[[:space:]]*=[[:space:]]*.*' "$file" 2>/dev/null \
            | sed -e 's/^[^=]*=[[:space:]]*//' -e 's/[[:space:]]*$//' || true)
    fi

    while IFS= read -r value; do
        [ -n "$value" ] || continue
        expanded=$(gitconfig_expand_include_path "$value" "$(dirname -- "$file")")
        if [ "$(resolve_path "$expanded")" = "$src" ]; then
            return 0
        fi
    done <<< "$values"

    return 1
}

setup_gitconfig() {
    local src="${script_path}/.gitconfig"
    local dst="${HOME}/.gitconfig"
    local current_name current_email tmp

    [ -f "$src" ] || return 0

    # Old deployment: ~/.gitconfig was a symlink into this repo. Report it in
    # check mode; migrate it in init/repair, keeping the identity this host is
    # using right now. The shared layer only sets `useConfigOnly`, so a local
    # file with no user.name/user.email would make every commit fail.
    if [ -L "$dst" ] && [ "$(resolve_path "$dst")" = "$(resolve_path "$src")" ]; then
        if [ "$MODE" = "check" ]; then
            yellow "check: $dst is a symlink into the repo (should be a local file that includes it)"
            mark_check_failure
            return 0
        fi
        if [ "$DRY_RUN" = "1" ]; then
            yellow "[dry-run] would replace the $dst symlink with a local file including $src"
            return 0
        fi
        current_name=$(git config --global user.name 2>/dev/null || true)
        current_email=$(git config --global user.email 2>/dev/null || true)
        if [ -n "${DOTFILES_GIT_NAME:-}" ]; then current_name="$DOTFILES_GIT_NAME"; fi
        if [ -n "${DOTFILES_GIT_EMAIL:-}" ]; then current_email="$DOTFILES_GIT_EMAIL"; fi
        backup_existing_path "$dst"
        gitconfig_include_block > "$dst"
        gitconfig_append_identity "$dst" "$current_name" "$current_email"
        yellow "gitconfig -> $dst (local file including $src)"
        return 0
    fi

    # Some other symlink (another dotfiles repo, a secrets mount…): not ours to
    # rewrite, and writing through it would mutate whatever it points at.
    if [ -L "$dst" ]; then
        [ "$MODE" = "check" ] \
            && yellow "note: $dst is a symlink outside this repo; leaving it alone"
        return 0
    fi

    if gitconfig_includes_repo "$dst"; then
        return 0
    fi

    if [ "$MODE" = "check" ]; then
        if [ -e "$dst" ]; then
            yellow "check: $dst exists but does not include $src"
        else
            yellow "check: missing $dst (would be created including $src)"
        fi
        mark_check_failure
        return 0
    fi

    if [ ! -e "$dst" ]; then
        if [ "$DRY_RUN" = "1" ]; then
            yellow "[dry-run] would create $dst including $src"
            return 0
        fi
        # Capture any identity git can already see (XDG config, env) before
        # creating ~/.gitconfig — once it exists, git stops reading the XDG
        # fallback and the shared layer intentionally carries no identity.
        current_name=$(git config --global user.name 2>/dev/null || true)
        current_email=$(git config --global user.email 2>/dev/null || true)
        if [ -n "${DOTFILES_GIT_NAME:-}" ]; then current_name="$DOTFILES_GIT_NAME"; fi
        if [ -n "${DOTFILES_GIT_EMAIL:-}" ]; then current_email="$DOTFILES_GIT_EMAIL"; fi
        gitconfig_include_block > "$dst"
        gitconfig_append_identity "$dst" "$current_name" "$current_email"
        yellow "gitconfig -> $dst (local file including $src)"
        return 0
    fi

    # Existing machine-local file without the include. Only `repair` rewrites
    # it, and it prepends the include so local values keep taking precedence.
    if [ "$MODE" != "repair" ]; then
        yellow "warn: $dst has no include for $src; run 'setup.sh repair' to add it"
        return 0
    fi
    if [ "$DRY_RUN" = "1" ]; then
        yellow "[dry-run] would prepend an include of $src to $dst"
        return 0
    fi
    tmp=$(mktemp "${TMPDIR:-/tmp}/dotfiles-gitconfig.XXXXXX")
    gitconfig_include_block > "$tmp"
    cat -- "$dst" >> "$tmp"
    backup_existing_path "$dst"
    mv -- "$tmp" "$dst"
    yellow "gitconfig -> $dst (prepended include of $src)"
}

link_config_entries() {
    local entry
    local name
    local child
    local child_name

    ensure_dir "$HOME/.config"
    while IFS= read -r -d '' entry; do
        name=$(basename "$entry")
        if [ -d "$entry" ] && [ ! -L "$entry" ]; then
            if ! ensure_directory_target "$HOME/.config/$name"; then
                continue
            fi

            while IFS= read -r -d '' child; do
                child_name=$(basename "$child")
                ensure_link "$child" "$HOME/.config/$name/$child_name"
            done < <(find "$entry" -maxdepth 1 -mindepth 1 ! -name ".gitmodules" ! -name "*.zwc" ! -name "package.toml" -print0)
        else
            ensure_link "$entry" "$HOME/.config/$name"
        fi
    done < <(find "$script_path/.config" -maxdepth 1 -mindepth 1 ! -name ".gitmodules" ! -name "*.zwc" ! -name "nvim" -print0)
}

# ---------------------------------------------------------------------------
# warn_unmanaged_nvim_entries — ~/.config/nvim is a LazyVim starter tree, so
# this repo only owns `lua/config` and `lua/plugins` (linked by setup_neovim);
# everything else under .config/nvim is excluded from link_config_entries and
# would NOT be deployed. Warn about anything we now track there so a new
# subdirectory is not silently dropped.
# ---------------------------------------------------------------------------
warn_unmanaged_nvim_entries() {
    local src_nvim="$script_path/.config/nvim"
    [ -d "$src_nvim" ] || return 0

    local rel
    while IFS= read -r -d '' rel; do
        rel=${rel#"$src_nvim"/}
        case "$rel" in
            lua/config/*|lua/plugins/*) ;;
            *)
                yellow "warn: .config/nvim/$rel is not linked (only lua/config, lua/plugins are managed)"
                ;;
        esac
    done < <(find "$src_nvim" -type f ! -name '.gitmodules' -print0 2>/dev/null)
    return 0
}

bootstrap_lazyvim_starter() {
    local home_nvim="$HOME/.config/nvim"
    local home_share="$HOME/.local/share/nvim"
    local home_cache="$HOME/.cache/nvim"
    local marker="$home_nvim/.dotfiles-lazyvim-starter"

    if [ "$MODE" = "check" ]; then
        if [ ! -e "$marker" ]; then
            yellow "check: nvim starter not bootstrapped ($home_nvim)"
            mark_check_failure
        fi
        return 0
    fi

    if [ "$DRY_RUN" = "1" ]; then
        yellow "[dry-run] would bootstrap LazyVim starter into $home_nvim (backing up existing nvim dirs)"
        return 0
    fi

    # Clone into a temp dir FIRST: a network/API failure must never leave the
    # user's existing nvim tree half-moved into .bak backups.
    local tmpdir
    tmpdir=$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-lazyvim.XXXXXX")
    register_temp_dir "$tmpdir"
    if ! git clone https://github.com/LazyVim/starter "$tmpdir/starter"; then
        remove_temp_dir "$tmpdir"
        cleanup_temp_dirs
        red "LazyVim starter clone failed; existing nvim config left untouched"
        return 1
    fi
    rm -rf "$tmpdir/starter/.git"
    rm -rf "$tmpdir/starter/lua/config" "$tmpdir/starter/lua/plugins"

    if [ -d "$home_nvim" ] || [ -L "$home_nvim" ]; then
        backup_existing_path "$home_nvim"
    fi
    if [ -d "$home_share" ] || [ -L "$home_share" ]; then
        backup_existing_path "$home_share"
    fi
    if [ -d "$home_cache" ] || [ -L "$home_cache" ]; then
        backup_existing_path "$home_cache"
    fi

    ensure_dir "$(dirname "$home_nvim")"
    mv "$tmpdir/starter" "$home_nvim"
    remove_temp_dir "$tmpdir"
    cleanup_temp_dirs

    ensure_link "$script_path/.config/nvim/lua/config" "$home_nvim/lua/config"
    ensure_link "$script_path/.config/nvim/lua/plugins" "$home_nvim/lua/plugins"
    touch "$marker"
}

setup_neovim() {
    local home_nvim="$HOME/.config/nvim"
    local marker="$home_nvim/.dotfiles-lazyvim-starter"
    local config_link="$home_nvim/lua/config"
    local plugins_link="$home_nvim/lua/plugins"

    warn_unmanaged_nvim_entries

    if [ "$MODE" = "check" ]; then
        if [ -e "$marker" ] || [ -L "$config_link" ] || [ -L "$plugins_link" ]; then
            if [ ! -e "$marker" ]; then
                yellow "check: nvim marker missing ($marker); repair will recreate it"
                mark_check_failure
            fi
            ensure_link "$script_path/.config/nvim/lua/config" "$config_link"
            ensure_link "$script_path/.config/nvim/lua/plugins" "$plugins_link"
        else
            yellow "check: ~/.config/nvim unmanaged; rerun with --bootstrap-nvim to adopt LazyVim starter"
        fi
        return 0
    fi

    if [ -e "$marker" ] || [ -L "$config_link" ] || [ -L "$plugins_link" ]; then
        ensure_dir "$home_nvim/lua"
        ensure_link "$script_path/.config/nvim/lua/config" "$config_link"
        ensure_link "$script_path/.config/nvim/lua/plugins" "$plugins_link"
        [ -e "$marker" ] || touch "$marker"
        return 0
    fi

    if [ "$BOOTSTRAP_NVIM" -eq 1 ] && [ "$MODE" = "init" ]; then
        bootstrap_lazyvim_starter
        return 0
    fi

    yellow "skip ~/.config/nvim (unmanaged); rerun init --bootstrap-nvim to adopt LazyVim starter"
}

link_tmux_and_bin() {
    red 'Init scripts...'
    ensure_link "${script_path}/tmuxinator" "$HOME/.tmuxinator"

    ensure_dir "$HOME/bin"
    while IFS= read -r -d '' binfile; do
        local base
        base=$(basename "$binfile")
        ensure_link "$binfile" "$HOME/bin/$base"
    done < <(find "$script_path/bin" -maxdepth 1 -mindepth 1 -type f -print0)
    yellow 'Init scripts finish.'
}

# ---------------------------------------------------------------------------
# noctty — a native Windows terminal built on Ghostty's core. Its config is at
# %LOCALAPPDATA%\noctty\config.ghostty, outside $HOME, so the generic
# .config/* linking can never reach it: copy the repo copy there when that
# directory exists (natively under Git Bash via %LOCALAPPDATA%, or from WSL
# via cmd.exe + wslpath). No-op on every other machine.
#
# The same machine-local view is reused for noctty's terminfo entry, which
# lives next to the app rather than in %LOCALAPPDATA%\noctty (see
# link_noctty_terminfo): compiling it into ~/.terminfo is what lets a WSL
# session report TERM=xterm-ghostty instead of xterm-256color.
# ---------------------------------------------------------------------------

# cmd.exe lookup for WSL. /etc/wsl.conf sets `[interop] appendWindowsPath = false`
# (the injected Windows PATH made every command lookup a 9p round-trip), so
# cmd.exe is no longer on PATH and a bare `command -v cmd.exe` would silently
# disable this whole section. Resolve it directly instead, and remember the
# absolute path in a variable so the two call sites stay consistent.
_wsl_cmd_exe=""
wsl_cmd_exe() {
    is_wsl || return 1
    command_exists wslpath || return 1
    if [ -n "$_wsl_cmd_exe" ] && [ -x "$_wsl_cmd_exe" ]; then
        printf '%s\n' "$_wsl_cmd_exe"
        return 0
    fi
    local candidate
    for candidate in /mnt/c/Windows/system32/cmd.exe /mnt/c/Windows/cmd.exe; do
        [ -x "$candidate" ] || continue
        _wsl_cmd_exe=$candidate
        printf '%s\n' "$candidate"
        return 0
    done
    # Last resort: an interop-enabled PATH (e.g. appendWindowsPath left at 1).
    command_exists cmd.exe || return 1
    _wsl_cmd_exe=$(command -v cmd.exe)
    printf '%s\n' "$_wsl_cmd_exe"
}

# noctty_localappdata — %LOCALAPPDATA% as a path this shell can stat, or
# failure when there is no Windows side to talk to (plain Linux/macOS). Git
# Bash resolves it natively; WSL goes through cmd.exe + wslpath, because
# /etc/wsl.conf sets appendWindowsPath = false (see wsl_cmd_exe above).
noctty_localappdata() {
    local base=""
    local cmd_bin=""
    if [ -n "${LOCALAPPDATA:-}" ]; then
        if command_exists cygpath; then
            base=$(cygpath -u "$LOCALAPPDATA")
        else
            base=$LOCALAPPDATA
        fi
    elif cmd_bin=$(wsl_cmd_exe); then
        command_exists wslpath || return 1
        base=$("$cmd_bin" /c 'echo %LOCALAPPDATA%' 2>/dev/null | tr -d '\r')
        [ -n "$base" ] || return 1
        base=$(wslpath -u "$base") || return 1
    fi
    [ -n "$base" ] || return 1
    printf '%s\n' "$base"
}

noctty_config_dst() {
    local base
    base=$(noctty_localappdata) || return 1
    printf '%s/noctty/config.ghostty\n' "$base"
}

# link_noctty_config — deploy the repo's noctty config to the Windows path.
# check reports drift; init/repair sync it (one-time .dotfiles.bak backup).
link_noctty_config() {
    local src="${script_path}/noctty/config.ghostty"
    local dst
    [ -f "$src" ] || return 0
    dst=$(noctty_config_dst) || return 0
    [ -d "$(dirname "$dst")" ] || return 0

    if [ -f "$dst" ] && cmp -s "$src" "$dst"; then
        return 0
    fi

    if [ "$MODE" = "check" ]; then
        if [ -e "$dst" ]; then
            yellow "check: noctty config differs (${dst})"
        else
            yellow "check: missing noctty config (${dst})"
        fi
        mark_check_failure
        return 0
    fi

    if [ "$DRY_RUN" = "1" ]; then
        yellow "[dry-run] would copy ${src} -> ${dst}"
        return 0
    fi

    if [ -e "$dst" ] && [ ! -e "${dst}.dotfiles.bak" ]; then
        cp -- "$dst" "${dst}.dotfiles.bak" 2>/dev/null || true
    fi
    if cp -- "$src" "$dst" 2>/dev/null; then
        yellow "noctty config -> ${dst}"
    else
        yellow "warn: could not write noctty config ${dst}"
    fi
}

# noctty's TERM is xterm-ghostty, and a WSL session only keeps that value when
# the distribution has a terminfo entry for it: noctty probes the distribution
# with infocmp and leaves TERM at xterm-256color otherwise (forwarding itself
# needs noctty >= 1.3.132). The entry ships with the app, so compile it into
# ~/.terminfo — user-level, no sudo. No-op without tic or without a noctty
# folder, so a machine with no Windows side is unaffected.

# noctty_win_path <windows-path> — translate a Windows path for this shell.
noctty_win_path() {
    if command_exists cygpath; then
        cygpath -u "$1" 2>/dev/null
    elif command_exists wslpath; then
        wslpath -u "$1" 2>/dev/null
    else
        return 1
    fi
}

# noctty_terminfo_src — the ghostty.terminfo shipped by the local noctty app,
# or failure when none is reachable. $DOTFILES_NOCTTY_DIR overrides the app
# folder (Windows path or an already translated one, e.g. a portable or Scoop
# copy that lives outside %LOCALAPPDATA%\Programs\noctty).
noctty_terminfo_src() {
    local dir="" cand=""
    local lad=""
    lad=$(noctty_localappdata 2>/dev/null) || lad=""

    for dir in \
        "${DOTFILES_NOCTTY_DIR:-}" \
        "${lad:+$lad/Programs/noctty}" \
        "${lad:+$lad/noctty}" \
        "$(noctty_win_path 'C:\Program Files\noctty' 2>/dev/null || true)"; do
        [ -n "$dir" ] || continue
        case "$dir" in
            [A-Za-z]:[\\/]*|*\\*)
                dir=$(noctty_win_path "$dir" 2>/dev/null) || continue
                ;;
        esac
        [ -n "$dir" ] || continue
        cand="$dir/share/terminfo/ghostty.terminfo"
        [ -f "$cand" ] || continue
        printf '%s\n' "$cand"
        return 0
    done
    return 1
}

# link_noctty_terminfo — compile that entry into ~/.terminfo. check reports a
# missing or outdated entry; init/repair compile it (stale after a noctty
# upgrade, which is exactly when the capabilities change).
link_noctty_terminfo() {
    local src=""
    local entry="$HOME/.terminfo/x/xterm-ghostty"

    src=$(noctty_terminfo_src) || return 0

    if [ -f "$entry" ] && [ "$entry" -nt "$src" ]; then
        return 0
    fi

    if [ "$MODE" = "check" ]; then
        if [ -f "$entry" ]; then
            yellow "check: noctty terminfo is older than ${src}"
        else
            yellow "check: missing noctty terminfo (${entry})"
        fi
        mark_check_failure
        return 0
    fi

    if [ "$DRY_RUN" = "1" ]; then
        yellow "[dry-run] would compile ${src} -> ${entry}"
        return 0
    fi

    command_exists tic || { yellow "warn: tic not found; skipped noctty terminfo"; return 0; }

    mkdir -p "$HOME/.terminfo"
    # tic notes that older tic versions may read the entry's description field
    # as an alias; upstream ships the file that way, so ignore its chatter.
    if tic -x -o "$HOME/.terminfo" "$src" >/dev/null 2>&1; then
        yellow "noctty terminfo -> ${entry}"
    else
        yellow "warn: could not compile noctty terminfo ${src}"
    fi
}

ensure_brew_tap_remote() {
    local tap=$1
    local remote=$2
    local repo

    if [ "$tap" = "brew" ]; then
        repo=$(brew --repo)
    else
        if ! brew tap | grep -qx "$tap"; then
            return 0
        fi
        repo=$(brew --repo "$tap")
    fi

    git -C "$repo" remote set-url origin "$remote"
}

install_missing_brew_packages() {
    if ! command_exists brew; then
        return 0
    fi

    local missing_formulae=()
    local missing_casks=()
    local installed_formulae installed_casks pkg formula_list cask_list

    # macOS uses the full Homebrew list; Linuxbrew (WSL) uses the curated
    # Linux subset so we do not duplicate what apt/releases already provide.
    # No casks on the Linux path — install_wsl_fonts handles fonts there.
    formula_list=("${brew_formulae[@]}")
    cask_list=("${brew_casks[@]}")
    if [ "$os" != "darwin" ]; then
        formula_list=("${brew_formulae_linux[@]}")
        cask_list=()
    fi

    # One `brew list` per kind instead of one fork per package (60+ calls).
    # `brew list -1` prints every installed formula/cask (including deps), so
    # exact-name membership is sufficient. Keep versioned formulae explicit
    # (e.g. python@3.14, openssl@3) instead of Homebrew aliases to avoid
    # repeated "already installed" warnings.
    installed_formulae="$(brew list --formula -1 2>/dev/null || true)"
    for pkg in "${formula_list[@]}"; do
        printf '%s\n' "$installed_formulae" | grep -qxF -- "$pkg" || missing_formulae+=("$pkg")
    done

    installed_casks="$(brew list --cask -1 2>/dev/null || true)"
    for pkg in "${cask_list[@]}"; do
        printf '%s\n' "$installed_casks" | grep -qxF -- "$pkg" || missing_casks+=("$pkg")
    done

    # Tolerate an unavailable bottle/disabled formula instead of letting set -e
    # abort the rest of setup. The Linux list is curated to avoid this, but the
    # failure mode is worse than a warning if an upstream name is ever pulled.
    if [ "${#missing_formulae[@]}" -gt 0 ]; then
        brew install "${missing_formulae[@]}" \
            || yellow "brew install failed for: ${missing_formulae[*]}"
    fi
    # --adopt lets Homebrew take ownership of matching artifacts that already
    # exist outside brew, common for fonts restored from backup/iCloud.
    if [ "${#missing_casks[@]}" -gt 0 ]; then
        brew install --cask --adopt "${missing_casks[@]}" \
            || yellow "brew install --cask failed for: ${missing_casks[*]}"
    fi
    return 0
}

install_brew_if_needed() {
    if command_exists brew; then
        return 0
    fi
    # Non-macOS: an already-present Linuxbrew is enough, never (re)install.
    if [ "$os" != "darwin" ] && linuxbrew_prefix >/dev/null 2>&1; then
        return 0
    fi

    if [ "$os" = "darwin" ]; then
        red 'Install brew...'
        bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/master/install.sh)"
        return 0
    fi

    # WSL mirrors macOS: install Homebrew on Linux (Linuxbrew) so the same
    # brew tooling is available. Generic Debian/Synology boxes keep using
    # apt + releases and never pull in a second package manager. Opt out with
    # DOTFILES_INSTALL_LINUXBREW=0.
    if is_wsl && [ "${DOTFILES_INSTALL_LINUXBREW:-1}" = "1" ]; then
        red 'Install linuxbrew...'
        NONINTERACTIVE=1 bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/master/install.sh)" \
            || yellow 'linuxbrew install failed; continuing without brew'
    fi
}

# Homebrew's installer only updates shell profiles; the current setup process
# still has the pre-install PATH. Eval `brew shellenv` so formulae installed in
# this same run (mise, etc.) are visible to later steps. Covers the macOS
# prefixes plus Linuxbrew on WSL.
sync_brew_shellenv() {
    local brew_bin="" candidate brew_shellenv
    for candidate in \
        /opt/homebrew/bin/brew /usr/local/bin/brew \
        /home/linuxbrew/.linuxbrew/bin/brew "$HOME/.linuxbrew/bin/brew"; do
        if [ -x "$candidate" ]; then
            brew_bin="$candidate"
            break
        fi
    done
    [ -n "$brew_bin" ] || return 0

    brew_shellenv="$("$brew_bin" shellenv 2>/dev/null)" || return 0
    eval "$brew_shellenv"
}

# ---------------------------------------------------------------------------
# Linux package installers (Entware + GitHub release tarballs)
# ---------------------------------------------------------------------------

# Detect WSL (Windows Subsystem for Linux). Used to opt WSL into the macOS-like
# Homebrew-on-Linux (Linuxbrew) path without changing the apt/releases behavior
# of generic Debian/Ubuntu or Synology hosts.
is_wsl() {
    [ "$os" = "linux" ] || return 1
    [ -n "${WSL_DISTRO_NAME:-}" ] && return 0
    [ -n "${WSL_INTEROP:-}" ] && return 0
    grep -qi microsoft /proc/version 2>/dev/null
}

# Linuxbrew prefix (Homebrew on Linux), the counterpart of macOS's
# /opt/homebrew and /usr/local trees. Prints the prefix when brew is installed.
linuxbrew_prefix() {
    local candidate
    for candidate in /home/linuxbrew/.linuxbrew "$HOME/.linuxbrew"; do
        [ -x "$candidate/bin/brew" ] && { printf '%s\n' "$candidate"; return 0; }
    done
    return 1
}

# Fetch a URL via the GitHub mirror, then fall back to direct.
# check_mode=1 skips the mirror — used for checksum files, which must come
# from the canonical GitHub release so a mirror cannot fake both artifact and
# digest.
gh_dl() {
    local url=$1
    local out=$2
    local check_mode=${3:-0}
    local mirror=${DOTFILES_GH_MIRROR-$GH_MIRROR_DEFAULT}
    if [ -n "$mirror" ] && [ "$check_mode" != "1" ]; then
        if curl -fsSL --connect-timeout 15 --max-time 240 "${mirror}${url}" -o "$out"; then
            return 0
        fi
    fi
    curl -fsSL --connect-timeout 15 --max-time 240 "$url" -o "$out"
}

# sha256_of — print the sha256 hex digest of a file (GNU or BSD tool).
sha256_of() {
    if command_exists sha256sum; then
        sha256sum "$1" | cut -d' ' -f1
    elif command_exists shasum; then
        shasum -a 256 "$1" | cut -d' ' -f1
    else
        return 1
    fi
}

# verify_sha256 <file> <expected-hex>
verify_sha256() {
    local actual
    actual=$(sha256_of "$1") || return 1
    [ "$actual" = "$2" ]
}

# is_elf <file> — true when the file starts with the ELF magic. Used to guard
# the "bare binary" release path (herdr, choose) so a bad URL that returns HTML
# or a redirect page is skipped instead of installed as an executable.
is_elf() {
    [ -f "$1" ] || return 1
    [ "$(od -An -tx1 -N4 "$1" 2>/dev/null | tr -d ' \n')" = "7f454c46" ]
}

# checksum_url_for — canonical checksum asset URL for verified release tools,
# derived from the download URL itself. Returns 1 for tools without official
# checksums (see the verify flag on linux_release_tools entries).
checksum_url_for() {
    local name=$1 url=$2 tag url_root cs_name
    case "$name" in
        starship|atuin)
            printf '%s.sha256\n' "$url"
            ;;
        lazygit|tuios|glow|carapace)
            # A checksums.txt next to the assets; needs the tag from the URL.
            tag=$(printf '%s\n' "$url" | sed -n 's|.*/download/\([^/]*\)/.*|\1|p')
            url_root=$(printf '%s\n' "$url" | sed -n 's|/releases/download/.*||p')
            cs_name=checksums.txt
            # carapace names it after the project/version: carapace-bin_<ver>_checksums.txt
            [ "$name" = "carapace" ] && cs_name="carapace-bin_${tag#v}_checksums.txt"
            printf '%s/releases/download/%s/%s\n' "$url_root" "$tag" "$cs_name"
            ;;
        bookokrat)
            # Per-asset sidecar: <asset>.sha256
            printf '%s.sha256\n' "$url"
            ;;
        zellij)
            url_root=${url%.tar.gz}
            printf '%s.sha256sum\n' "$url_root"
            ;;
        # yq's `checksums` file is a multi-algorithm transcript, not a plain
        # sha256 list, so it cannot be parsed reliably — install unverified.
        topgrade|zoxide|delta|dust|hyperfine|gitui|fastfetch|yazi)
            return 1
            ;;
        *)
            return 1
            ;;
    esac
}

# Resolve the latest release tag for a repo. Prefer following the
# github.com/<repo>/releases/latest redirect (no API quota, no auth); fall back
# to api.github.com (queried directly — the gh-proxy mirror returns 403 for the
# API) with the response parsed without jq so this works on barebones Synology
# shells.
gh_latest_tag() {
    local repo=$1
    local response tag

    # 1) Redirect method. The effective URL ends in /releases/tag/<tag>.
    tag=$(curl -fsSLI -o /dev/null -w '%{url_effective}' \
        --connect-timeout 10 --max-time 30 \
        "https://github.com/${repo}/releases/latest" 2>/dev/null \
        | sed -n 's|.*/releases/tag/||p') || tag=""
    tag=${tag%%\?*}
    tag=${tag%%#*}
    case "$tag" in
        ""|*/*|*releases*) tag="" ;;
    esac
    if [ -n "$tag" ]; then
        printf '%s\n' "$tag"
        return 0
    fi

    # 2) API fallback.
    local curl_args=(-fsSL --connect-timeout 10 --max-time 30)

    if [ -n "${GITHUB_TOKEN:-}" ]; then
        curl_args+=(-H "Authorization: Bearer ${GITHUB_TOKEN}")
    fi

    response=$(curl "${curl_args[@]}" \
        "https://api.github.com/repos/${repo}/releases/latest" 2>/dev/null) || {
        yellow "GitHub release lookup failed for $repo; set GITHUB_TOKEN if rate-limited, or check network/proxy access to github.com" >&2
        return 1
    }

    tag=$(printf '%s\n' "$response" \
        | sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' \
        | head -1)
    if [ -z "$tag" ]; then
        yellow "GitHub API response for $repo did not include a latest release tag; set GITHUB_TOKEN if this is a rate-limit issue" >&2
        return 1
    fi

    printf '%s\n' "$tag"
}

# ── Release-tool version detection ─────────────────────────────────────────
# These binaries have no generic updater: topgrade covers none of them, and this
# installer used to skip anything already installed, so a machine kept whatever
# version the first install happened to fetch (the reason Linux tuios binaries
# went stale). The installer below therefore compares the installed version with
# the latest release tag and only re-downloads what is behind.
#
# Detection runs the binary itself. Output layouts vary ("jj 0.46.0-7d3823…",
# "yq (https://…) version v4.54.1", yazi's multi-line banner, procs' quoted
# "0.14.12 ( rev: …)"), so this is a token search for the tag version rather
# than a field parse.
release_tool_version_output() {
    local name=$1 out=""
    if command_exists timeout; then
        # A TUI that ignores --version must not hold the whole update hostage.
        out=$(timeout 5 "$name" --version 2>/dev/null) || out=""
        if [ -z "$out" ]; then
            out=$(timeout 5 "$name" -v 2>/dev/null) || out=""
        fi
    else
        out=$("$name" --version 2>/dev/null) || out=""
        if [ -z "$out" ]; then
            out=$("$name" -v 2>/dev/null) || out=""
        fi
    fi
    printf '%s\n' "$out"
}

# release_tool_state <name> <version-from-tag>
#   0 = installed version is current, 1 = outdated, 2 = version unreadable
release_tool_state() {
    local name=$1 want=$2 out pattern
    out=$(release_tool_version_output "$name")
    if [ -z "$out" ]; then
        return 2
    fi
    pattern=${want//./\\.}
    # Trailing boundary is "not a digit" so a git-describe suffix (jj) or a
    # quoted build string (procs) still matches, while 0.9.1 does not match
    # 0.9.10 and 0.9.10 does not match 0.9.1.
    if printf '%s\n' "$out" | grep -qE "(^|[^0-9A-Za-z._-])v?${pattern}([^0-9]|$)"; then
        return 0
    fi
    return 1
}

# release_tools_have_work — false when install-only mode finds every managed tool
# already present, so the section can return without touching the network.
release_tools_have_work() {
    [ "${DOTFILES_RELEASES_REFRESH:-0}" = "1" ] && return 0
    local entry name repo url bin_path
    for entry in "${linux_release_tools[@]}"; do
        IFS='|' read -r name repo url bin_path <<<"$entry"
        if [ ! -x "$HOME/bin/$name" ] && ! command_exists "$name"; then
            return 0
        fi
    done
    return 1
}

# One cheap reachability probe: every entry needs its latest tag from GitHub, so
# when the network is down the loop should fail once instead of hanging on a
# couple of dozen curl timeouts.
github_reachable() {
    curl -fsSI -o /dev/null --connect-timeout 5 --max-time 15 \
        --retry 3 --retry-delay 1 --retry-all-errors https://github.com/ >/dev/null 2>&1
}

# Install one tool entry from linux_release_tools, or refresh it when the
# installed copy is older than the latest release.
# Args: name, repo, url_template, bin_path_template
install_linux_release_tool() {
    local name=$1
    local repo=$2
    local url_tpl=$3
    local bin_tpl=$4
    local target="$HOME/bin/$name"

    # Which copy this section owns: the one it installed in ~/bin, or one the
    # tool itself put in ~/.local/bin (mise).
    local existing="" resolved=""
    if [ -x "$target" ]; then
        existing="$target"
    else
        resolved=$(command -v "$name" 2>/dev/null) || resolved=""
        case "$resolved" in
            "$HOME/.local/bin/"*) existing="$resolved" ;;
        esac
    fi

    # Install-only mode: an installed binary needs no work, so `setup.sh init`
    # stays offline-cheap. DOTFILES_RELEASES_REFRESH=1 (set by update_all.sh)
    # turns the section into "bring the managed copies up to date".
    if [ -n "$existing" ] && [ "${DOTFILES_RELEASES_REFRESH:-0}" != "1" ]; then
        return 0
    fi

    # Respect a copy already provided by the distro or another install channel
    # (apt zoxide, brew, Entware): not ours to overwrite, and stacking a second
    # binary in ~/bin would shadow it. Checked before the tag lookup so tools we
    # do not manage cost no network round-trip.
    if [ -z "$existing" ] && command_exists "$name"; then
        return 0
    fi

    local linux_arch linux_arch_lazygit linux_arch_fastfetch linux_arch_mise linux_arch_arm64 linux_arch_amd64_arm64 tag ver url bin_path
    linux_arch=$(linux_release_arch) || {
        yellow "skip $name (unsupported Linux architecture: $(uname -m))"
        return 0
    }
    linux_arch_lazygit=$(linux_release_arch_arm64) || linux_arch_lazygit="$linux_arch"
    linux_arch_fastfetch=$(linux_release_arch_fastfetch) || linux_arch_fastfetch="$linux_arch"
    linux_arch_mise=$(linux_release_arch_mise) || linux_arch_mise="$linux_arch"
    linux_arch_arm64=$(linux_release_arch_arm64) || linux_arch_arm64="$linux_arch"
    linux_arch_amd64_arm64=$(linux_release_arch_amd64_arm64) || linux_arch_amd64_arm64="$linux_arch"
    # set -e aborts the whole script if this command-substitution assignment
    # returns nonzero; absorb the exit so the -z skip below actually runs
    # instead of killing the entire install on a single API failure.
    tag=$(gh_latest_tag "$repo") || tag=""
    if [ -z "$tag" ]; then
        yellow "skip $name (could not resolve latest tag for $repo)"
        return 1
    fi
    ver="${tag#v}"

    if [ -n "$existing" ]; then
        local state=0
        release_tool_state "$name" "$ver" || state=$?
        case "$state" in
            0)
                echo "$name $ver is current ($existing)"
                return 0
                ;;
            2)
                # Re-downloading on every run just because the version banner is
                # unparsable would be worse than leaving a working binary alone.
                yellow "skip $name (installed at $existing but reports no version; update it by hand if needed)"
                return 1
                ;;
        esac
        target="$existing"
        echo "updating $name -> $ver ($target)"
    fi

    url=${url_tpl//\{TAG\}/$tag}
    url=${url//\{VER\}/$ver}
    url=${url//\{LINUX_ARCH\}/$linux_arch}
    url=${url//\{LINUX_ARCH_LAZYGIT\}/$linux_arch_lazygit}
    url=${url//\{LINUX_ARCH_FASTFETCH\}/$linux_arch_fastfetch}
    url=${url//\{LINUX_ARCH_MISE\}/$linux_arch_mise}
    url=${url//\{LINUX_ARCH_ARM64\}/$linux_arch_arm64}
    url=${url//\{LINUX_ARCH_AMD64_ARM64\}/$linux_arch_amd64_arm64}
    bin_path=${bin_tpl//\{TAG\}/$tag}
    bin_path=${bin_path//\{VER\}/$ver}
    bin_path=${bin_path//\{LINUX_ARCH\}/$linux_arch}
    bin_path=${bin_path//\{LINUX_ARCH_LAZYGIT\}/$linux_arch_lazygit}
    bin_path=${bin_path//\{LINUX_ARCH_FASTFETCH\}/$linux_arch_fastfetch}
    bin_path=${bin_path//\{LINUX_ARCH_MISE\}/$linux_arch_mise}
    bin_path=${bin_path//\{LINUX_ARCH_ARM64\}/$linux_arch_arm64}
    bin_path=${bin_path//\{LINUX_ARCH_AMD64_ARM64\}/$linux_arch_amd64_arm64}

    local workdir
    workdir=$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-$name.XXXXXX") || return 1
    register_temp_dir "$workdir"
    # RETURN fires on every `return` path and is auto-cleared afterwards, so it
    # never clobbers the global EXIT handler (which kills background jobs).
    # Interruption between/before returns is covered by register_temp_dir +
    # the global EXIT trap's cleanup_temp_dirs.
    # shellcheck disable=SC2064
    trap "rm -rf -- '$workdir'" RETURN

    local archive="$workdir/pkg"
    if ! gh_dl "$url" "$archive"; then
        yellow "skip $name (download failed: $url)"
        return 1
    fi

    # Integrity: tools whose releases ship official checksums are verified
    # (checksum fetched from GitHub directly — never the mirror). A mismatch
    # triggers one direct re-download; still-bad or unavailable checksums
    # skip the tool rather than install an unverifiable binary.
    #
    # Most releases publish the *archive* digest; zellij publishes the digest
    # of the extracted binary instead (filename-less, referencing
    # target/<triple>/release/zellij), so its check is deferred until after
    # extraction via verify_binary.
    local cs_url cs_file want verify_binary=0
    if cs_url=$(checksum_url_for "$name" "$url"); then
        cs_file="$workdir/pkg.sha256"
        if ! gh_dl "$cs_url" "$cs_file" 1; then
            yellow "skip $name (checksum fetch failed: $cs_url)"
            return 1
        fi
        [ "$name" = "zellij" ] && verify_binary=1
        # Filename matching is case-insensitive: lazygit's checksums.txt uses
        # lazygit_<ver>_linux_x86_64.tar.gz while the asset URL says Linux.
        # pipefail makes a non-matching grep abort the whole assignment, but "no
        # filename in the checksum file" is expected (some releases ship only the
        # digest), so neutralize the pipeline status before the fallback.
        want=$(grep -iF -- "$(basename "$url")" "$cs_file" 2>/dev/null \
               | grep -oE '\b[0-9a-fA-F]{64}\b' | head -1) || true
        [ -n "$want" ] || want=$(grep -oE '\b[0-9a-fA-F]{64}\b' "$cs_file" 2>/dev/null | head -1) || true
        if [ -z "$want" ]; then
            yellow "skip $name (no usable digest in $cs_url)"
            return 1
        fi
        if [ "$verify_binary" -eq 0 ] && ! verify_sha256 "$archive" "$want"; then
            yellow "$name checksum mismatch via mirror; re-downloading direct from GitHub"
            if ! gh_dl "$url" "$archive" 1 || ! verify_sha256 "$archive" "$want"; then
                red "skip $name (checksum verification FAILED for $url — possible corruption or MITM)"
                return 1
            fi
        fi
    fi

    case "$url" in
        *.zip)
            if command_exists unzip; then
                (cd "$workdir" && unzip -o -q pkg) || { yellow "skip $name (unzip failed)"; return 1; }
            elif [ -x /opt/bin/unzip ]; then
                (cd "$workdir" && /opt/bin/unzip -o -q pkg) || { yellow "skip $name (unzip failed)"; return 1; }
            else
                yellow "skip $name (need unzip for $url)"
                return 1
            fi
            ;;
        *.tar.gz|*.tgz)
            (cd "$workdir" && tar -xzf pkg) || { yellow "skip $name (extract failed)"; return 1; }
            ;;
        *.gz)
            # Single gzipped binary.
            gunzip -c "$archive" > "$workdir/$bin_path" \
                || { yellow "skip $name (gunzip failed)"; return 1; }
            ;;
        *)
            # No archive extension: some projects (herdr, choose) publish the
            # bare binary itself. Require ELF so a bad URL returning HTML fails
            # closed instead of installing a text file as an executable.
            if [ "$bin_path" != "$name" ] || ! is_elf "$archive"; then
                yellow "skip $name (unknown archive type: $url)"
                return 1
            fi
            cp -- "$archive" "$workdir/$bin_path" \
                || { yellow "skip $name (binary copy failed)"; return 1; }
            ;;
    esac

    if [ ! -f "$workdir/$bin_path" ]; then
        yellow "skip $name (binary not found at $bin_path inside archive)"
        return 1
    fi

    # Catch a downloaded non-binary (e.g. a redirect/HTML page) before it is
    # installed. The executable bit is set below, so only the format matters.
    if ! is_elf "$workdir/$bin_path"; then
        yellow "skip $name (extracted file is not an ELF binary)"
        return 1
    fi

    if [ "$verify_binary" -eq 1 ] && ! verify_sha256 "$workdir/$bin_path" "$want"; then
        red "skip $name (binary checksum verification FAILED for $url — possible corruption or MITM)"
        return 1
    fi

    ensure_dir "$(dirname "$target")" || return 1
    chmod +x "$workdir/$bin_path" || return 1
    mv "$workdir/$bin_path" "$target" || return 1
    echo "installed $name -> $target"
}

install_linux_release_tools() {
    if [ "$os" != "linux" ]; then
        return 0
    fi
    if ! release_tools_have_work; then
        yellow "release tools already installed (DOTFILES_RELEASES_REFRESH=1 checks for updates)"
        return 0
    fi
    if ! command_exists curl || ! command_exists tar; then
        yellow "skip linux release tools (curl or tar missing)"
        release_failed_tools+=("releases (curl/tar missing)")
        return 0
    fi
    if ! github_reachable; then
        yellow "skip linux release tools (github.com unreachable)"
        release_failed_tools+=("releases (GitHub unreachable)")
        return 0
    fi

    red 'Install linux release tools...'
    local entry name repo url bin_path
    for entry in "${linux_release_tools[@]}"; do
        IFS='|' read -r name repo url bin_path <<<"$entry"
        if ! install_linux_release_tool "$name" "$repo" "$url" "$bin_path"; then
            release_failed_tools+=("$name")
        fi
    done
    yellow 'Install linux release tools finish.'
}

install_entware_packages() {
    if [ "$os" != "linux" ] || [ ! -x /opt/bin/opkg ]; then
        return 0
    fi

    local pkg installed missing=()
    installed=$(/opt/bin/opkg list-installed 2>/dev/null | awk '{print $1}')
    for pkg in "${entware_packages[@]}"; do
        if ! printf '%s\n' "$installed" | grep -qx "$pkg"; then
            missing+=("$pkg")
        fi
    done

    [ "${#missing[@]}" -eq 0 ] && return 0

    red "Install entware packages: ${missing[*]}"
    # opkg writes to /opt — needs root. Try without sudo first (some Synology
    # boxes let the user write /opt directly), then sudo -n if available.
    if /opt/bin/opkg install "${missing[@]}" 2>/dev/null; then
        return 0
    fi
    if command_exists sudo && sudo -n true 2>/dev/null; then
        sudo /opt/bin/opkg install "${missing[@]}" || yellow "opkg install failed"
    else
        yellow "skip opkg install (need root); run manually: sudo /opt/bin/opkg install ${missing[*]}"
    fi
}

# ---------------------------------------------------------------------------
# Debian/Ubuntu package installs (apt)
# ---------------------------------------------------------------------------

# True on distros that use apt. Synology DSM also reports linux but ships no
# apt; those boxes keep using the Entware/release-tarball paths instead.
apt_is_available() {
    [ "$os" = "linux" ] || return 1
    command_exists apt-get && [ -f /etc/debian_version ]
}

# Run an apt/dpkg command as root. Prefer passwordless sudo so unattended runs
# work; returns non-zero when neither root nor passwordless sudo is available.
apt_run() {
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    elif command_exists sudo && sudo -n true 2>/dev/null; then
        sudo "$@"
    else
        return 1
    fi
}

# Debian renames a couple of upstream binaries; expose the names the shell
# config and fzf integration expect via ~/.local/bin (already first on PATH).
install_apt_command_shims() {
    local pair src_cmd shim_name src shim
    for pair in "batcat:bat" "fdfind:fd"; do
        src_cmd=${pair%%:*}
        shim_name=${pair#*:}
        src=$(command -v "$src_cmd" 2>/dev/null) || continue
        shim="$HOME/.local/bin/$shim_name"
        if [ -e "$shim" ] || [ -L "$shim" ]; then
            continue
        fi
        if [ "$DRY_RUN" = "1" ]; then
            yellow "[dry-run] would link $shim -> $src"
            continue
        fi
        ensure_dir "$(dirname "$shim")"
        ln -s "$src" "$shim"
    done
}

# Packages apt also carries but that another channel owns on this host. Only
# fzf qualifies today: stay in apt_packages for plain Debian/Ubuntu (apt is the
# only channel there), let Linuxbrew own it on WSL. Installing both leaves a
# second `fzf` on PATH, so `which fzf` (and the key-bindings it sources) then
# depends on PATH order and shell hash state — that is exactly how a fresh brew
# fzf ends up shadowed by /usr/bin/fzf.
apt_pkg_owned_by_brew() {
    case "$1" in
        fzf) ;;
        *) return 1 ;;
    esac
    is_wsl || return 1
    section_requested "brew" || return 1
    if command_exists brew || linuxbrew_prefix >/dev/null 2>&1; then
        return 0
    fi
    # Fresh WSL box: the brew section right after this one installs Linuxbrew.
    [ "${DOTFILES_INSTALL_LINUXBREW:-1}" = "1" ]
}

install_apt_packages() {
    if ! apt_is_available; then
        return 0
    fi

    if ! apt_run true; then
        yellow "skip apt packages (need root); rerun with sudo or install manually: ${apt_packages[*]}"
        return 0
    fi

    # Switch to a China mirror before touching the network so the first install
    # run benefits from it too (the mirrors section calls this again for
    # --only mirrors; both invocations are no-ops once switched).
    configure_apt_mirror

    red 'Update apt package lists...'
    apt_run apt-get update -qq || yellow 'apt-get update failed; using cached lists'
    # Snapshot installed packages once instead of one dpkg-query per package.
    local installed
    installed=$(dpkg-query -W -f='${Package}\n' 2>/dev/null || true)

    local pkg missing=() skipped=() brew_owned=()
    for pkg in "${apt_packages[@]}"; do
        if apt_pkg_owned_by_brew "$pkg"; then
            brew_owned+=("$pkg")
            continue
        fi
        if ! apt-cache show "$pkg" >/dev/null 2>&1; then
            skipped+=("$pkg")
        elif ! printf '%s\n' "$installed" | grep -qxF -- "$pkg"; then
            missing+=("$pkg")
        fi
    done

    [ "${#brew_owned[@]}" -gt 0 ] \
        && echo "apt: ${brew_owned[*]} comes from Linuxbrew instead (see brew_formulae_linux)"

    # An earlier run (or a manual install) may have left the apt copy behind.
    # Removing packages needs root and is not ours to decide, but an unqualified
    # `which fzf` picking the wrong one is what makes this invisible, so say it.
    local owned
    for owned in "${brew_owned[@]}"; do
        printf '%s\n' "$installed" | grep -qxF -- "$owned" \
            && yellow "note: apt also has '$owned' installed; remove it so only the Linuxbrew copy is on PATH: sudo apt remove $owned"
    done

    [ "${#skipped[@]}" -gt 0 ] \
        && yellow "skip packages unavailable to apt: ${skipped[*]}"

    if [ "${#missing[@]}" -eq 0 ]; then
        echo 'apt packages already installed'
        install_apt_command_shims
        return 0
    fi

    red "Install apt packages: ${missing[*]}"
    if ! apt_run env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${missing[@]}"; then
        yellow "apt-get install failed for: ${missing[*]}"
    fi

    install_apt_command_shims
}

# ---------------------------------------------------------------------------
# Neovim (official release tarball)
#
# Debian/Ubuntu's neovim is far too old for this LazyVim config. The upstream
# archive is a full tree (bin/nvim + share/nvim/runtime), so unlike the
# single-binary linux_release_tools it is unpacked under ~/.local/opt and only
# bin/nvim is linked into ~/.local/bin (already first on PATH). Neovim resolves
# its runtime from the real executable, so the symlink is safe.
# ---------------------------------------------------------------------------
install_neovim_release() {
    if [ "$os" != "linux" ]; then
        return 0
    fi
    local opt_dir="$HOME/.local/opt/nvim"
    local target="$HOME/.local/bin/nvim"
    local managed=0
    # Only refresh our exact symlink; leave apt/brew/manual installs alone.
    if [ -L "$target" ] && [ "$(readlink "$target")" = "$opt_dir/bin/nvim" ]; then
        managed=1
        [ "${DOTFILES_RELEASES_REFRESH:-0}" = "1" ] || return 0
    elif command_exists nvim || [ -e "$target" ] || [ -L "$target" ]; then
        return 0
    fi
    if ! command_exists curl || ! command_exists tar; then
        yellow 'skip neovim (curl or tar missing)'
        return 1
    fi

    local arch
    case "$(uname -m)" in
        x86_64|amd64) arch=x86_64 ;;
        aarch64|arm64) arch=arm64 ;;
        *) yellow "skip neovim (unsupported architecture: $(uname -m))"; return 0 ;;
    esac

    local tag url
    tag=$(gh_latest_tag neovim/neovim) || tag=""
    if [ -z "$tag" ]; then
        yellow 'skip neovim (could not resolve latest tag)'
        return 1
    fi
    if [ "$managed" -eq 1 ] && [ -x "$opt_dir/bin/nvim" ]; then
        local state=0
        release_tool_state "$opt_dir/bin/nvim" "${tag#v}" || state=$?
        case "$state" in
            0) echo "neovim $tag is current ($target)"; return 0 ;;
            2) yellow 'neovim version unreadable; update it by hand'; return 1 ;;
        esac
    fi
    url="https://github.com/neovim/neovim/releases/download/${tag}/nvim-linux-${arch}.tar.gz"

    if [ "$DRY_RUN" = "1" ]; then
        yellow "[dry-run] would install neovim $tag to $HOME/.local/opt/nvim"
        return 0
    fi

    local workdir
    workdir=$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-neovim.XXXXXX") || return 1
    register_temp_dir "$workdir"
    # shellcheck disable=SC2064
    trap "rm -rf -- '$workdir'" RETURN

    if ! gh_dl "$url" "$workdir/pkg.tar.gz"; then
        yellow "skip neovim (download failed: $url)"
        return 1
    fi
    if ! (cd "$workdir" && tar -xzf pkg.tar.gz); then
        yellow 'skip neovim (extract failed)'
        return 1
    fi
    if [ ! -x "$workdir/nvim-linux-${arch}/bin/nvim" ]; then
        yellow "skip neovim (bin/nvim not found in $url)"
        return 1
    fi

    ensure_dir "$HOME/.local/opt" || return 1
    ensure_dir "$HOME/.local/bin" || return 1
    # Stage on the destination filesystem before replacing the runtime tree.
    local staged previous="$opt_dir.previous.$$"
    staged=$(mktemp -d "$HOME/.local/opt/.nvim.XXXXXX") || return 1
    register_temp_dir "$staged"
    mv "$workdir/nvim-linux-${arch}" "$staged/runtime" || return 1
    if [ -e "$opt_dir" ] || [ -L "$opt_dir" ]; then
        mv "$opt_dir" "$previous" || return 1
    fi
    if ! mv "$staged/runtime" "$opt_dir"; then
        [ ! -e "$previous" ] || mv "$previous" "$opt_dir"
        return 1
    fi
    ln -sf "$opt_dir/bin/nvim" "$target" || return 1
    rm -rf "$previous" "$staged" || return 1
    echo "installed neovim -> $target"
}

# ---------------------------------------------------------------------------
# WSL fonts — the Linux counterpart of the macOS font casks (brew_casks).
# Debian/Ubuntu ships fonts-firacode/fonts-hack-ttf but not the Nerd Font
# patched Hack or the Sarasa Mono SC CJK face that the ghostty/starship configs
# expect, so fetch them from upstream into the fontconfig user dir and refresh
# the cache. Linuxbrew casks are deliberately avoided here: Homebrew's cask
# JSON bakes in the macOS ~/Library/Fonts target even on Linux.
# ---------------------------------------------------------------------------

# install_font_archive <name> <repo> <asset-template> <glob> <dest-dir>
# {VER} in the asset template is the tag without its leading "v".
install_font_archive() {
    local name=$1 repo=$2 asset_tpl=$3 glob_pat=$4 dest=$5
    local tag ver url workdir sevenzip

    tag=$(gh_latest_tag "$repo") || tag=""
    if [ -z "$tag" ]; then
        yellow "skip $name font (could not resolve latest tag for $repo)"
        return 1
    fi
    ver="${tag#v}"
    url="https://github.com/${repo}/releases/download/${tag}/${asset_tpl//\{VER\}/$ver}"

    workdir=$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-font-$name.XXXXXX")
    register_temp_dir "$workdir"
    # shellcheck disable=SC2064
    trap "rm -rf -- '$workdir'" RETURN

    if ! gh_dl "$url" "$workdir/pkg"; then
        yellow "skip $name font (download failed: $url)"
        return 1
    fi

    case "$asset_tpl" in
        *.7z)
            sevenzip=""
            local c
            for c in 7z 7za 7zr; do
                command_exists "$c" && { sevenzip="$c"; break; }
            done
            if [ -z "$sevenzip" ]; then
                yellow "skip $name font (need p7zip-full)"
                return 1
            fi
            (cd "$workdir" && "$sevenzip" x -y -bd -bso0 pkg) \
                || { yellow "skip $name font (7z extract failed)"; return 1; }
            ;;
        *.tar.xz|*.txz)
            (cd "$workdir" && tar -xJf pkg) \
                || { yellow "skip $name font (extract failed)"; return 1; }
            ;;
        *)
            yellow "skip $name font (unsupported archive: $url)"
            return 1
            ;;
    esac

    ensure_dir "$dest"
    local found=0 f
    while IFS= read -r -d '' f; do
        mv -f -- "$f" "$dest/"
        found=1
    done < <(find "$workdir" -type f -name "$glob_pat" -print0 2>/dev/null)

    if [ "$found" -eq 0 ]; then
        yellow "skip $name font (no $glob_pat in archive)"
        return 1
    fi
    echo "installed $name font -> $dest"
    return 0
}

install_wsl_fonts() {
    if ! is_wsl; then
        return 0
    fi
    if ! command_exists curl; then
        yellow 'skip WSL fonts (curl missing)'
        return 0
    fi
    if ! command_exists fc-cache; then
        yellow 'skip WSL fonts (fc-cache missing)'
        return 0
    fi

    local font_root="${XDG_DATA_HOME:-$HOME/.local/share}/fonts"
    local hack_dir="$font_root/HackNerdFont"
    local sarasa_dir="$font_root/SarasaMonoSC"
    local installed=0

    # Hack Nerd Font: small .tar.xz, extracted with plain tar.
    if ! ls "$hack_dir"/*.ttf >/dev/null 2>&1; then
        install_font_archive "Hack" "ryanoasis/nerd-fonts" \
            "Hack.tar.xz" "*.ttf" "$hack_dir" && installed=1
    fi

    # Sarasa Mono SC (CJK monospace). Upstream only publishes .7z for the TTF
    # builds, so this needs p7zip (apt_packages ships p7zip-full).
    if ! ls "$sarasa_dir"/*.ttf >/dev/null 2>&1; then
        install_font_archive "SarasaMonoSC" "be5invis/Sarasa-Gothic" \
            "SarasaMonoSC-TTF-{VER}.7z" "*.ttf" "$sarasa_dir" && installed=1
    fi

    if [ "$installed" -eq 1 ]; then
        fc-cache -f >/dev/null 2>&1 || true
        echo "installed WSL fonts under $font_root"
    fi
}

configure_brew_mirrors() {
    # Mirror the gating used for the HOMEBREW_*_GIT_REMOTE env exports in
    # common.sh: skip when the CN mirror is disabled. Set
    # DOTFILES_CONFIGURE_BREW_MIRRORS=1 to force-enable regardless.
    local configure="${DOTFILES_CONFIGURE_BREW_MIRRORS:-${USE_CN_MIRROR:-1}}"
    [ "$configure" = "1" ] || return 0

    if ! command_exists brew || ! command_exists git; then
        return 0
    fi

    ensure_brew_tap_remote brew https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git
    ensure_brew_tap_remote homebrew/core https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/homebrew-core.git
    ensure_brew_tap_remote homebrew/cask https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/homebrew-cask.git
}

# Point the default Ubuntu archive hosts at a China mirror. Conservative and
# idempotent: only files that still reference archive.ubuntu.com /
# security.ubuntu.com are rewritten (a box already on a mirror is left alone),
# each backed up once, and non-Ubuntu distros are skipped entirely. Override
# the mirror with DOTFILES_APT_MIRROR, or disable with
# DOTFILES_CONFIGURE_APT_MIRROR=0.
configure_apt_mirror() {
    local configure="${DOTFILES_CONFIGURE_APT_MIRROR:-${USE_CN_MIRROR:-1}}"
    [ "$configure" = "1" ] || return 0
    apt_is_available || return 0
    grep -q '^ID=ubuntu' /etc/os-release 2>/dev/null || return 0

    local mirror="${DOTFILES_APT_MIRROR:-https://mirrors.tuna.tsinghua.edu.cn/ubuntu}"
    local file tmp changed=0

    # The mirror is interpolated into a #-delimited sed script below, where
    # # (delimiter) and & \ (replacement side) are special characters. Real
    # mirror URLs never contain them; refuse loudly instead of silently
    # corrupting sources.list (e.g. a DOTFILES_APT_MIRROR with a fragment or
    # query string).
    if printf '%s' "$mirror" | grep -q '[#&\\]'; then
        yellow "skip apt mirror (DOTFILES_APT_MIRROR has sed-special chars: $mirror)"
        return 0
    fi

    for file in /etc/apt/sources.list /etc/apt/sources.list.d/*; do
        [ -f "$file" ] || continue
        grep -qE 'https?://(archive|security)\.ubuntu\.com/ubuntu' "$file" || continue

        if [ "$DRY_RUN" = "1" ]; then
            yellow "[dry-run] would point $file at $mirror"
            continue
        fi
        if ! apt_run true; then
            yellow "skip apt mirror ($file needs root)"
            continue
        fi

        tmp=$(mktemp)
        sed -E "s#https?://(archive|security)\.ubuntu\.com/ubuntu#${mirror}#g" "$file" > "$tmp"
        apt_run cp -a -- "$file" "${file}.bak.${BACKUP_SUFFIX}"
        apt_run cp -- "$tmp" "$file"
        rm -f "$tmp"
        changed=$((changed + 1))
    done

    [ "$changed" -eq 0 ] && return 0

    yellow "apt sources now use $mirror (backups: *.bak.${BACKUP_SUFFIX})"
    apt_run apt-get update -qq || yellow 'apt-get update after mirror switch failed'
}

configure_package_mirrors() {
    local configure_language_mirrors="${DOTFILES_CONFIGURE_LANGUAGE_MIRRORS:-${USE_CN_MIRROR:-1}}"
    if [ "$configure_language_mirrors" != "1" ]; then
        return 0
    fi

    if command_exists npm; then
        npm config set registry https://mirrors.tencent.com/npm/ \
            || yellow "npm registry config failed"
    fi

    if command_exists gem; then
        if ruby_is_macos_system_ruby; then
            yellow "skip gem mirror config (macOS system Ruby is too old/noisy)"
        elif ! gem sources --list 2>/dev/null | grep -Fq 'https://mirrors.tencent.com/rubygems/'; then
            # Only drop rubygems.org once the mirror is actually registered;
            # otherwise a failed `sources --add` (dead mirror/network) would
            # leave gem with no source at all. `gem sources` hits the network,
            # so failures are warnings, never fatal under set -e.
            # Keep this on https: clouds increasingly block outbound port 80
            # (it timed out on an Aliyun ECS while https returned 200).
            if gem sources --add https://mirrors.tencent.com/rubygems/; then
                gem sources --remove https://rubygems.org/ \
                    || yellow "gem source remove failed; keeping rubygems.org"
            else
                yellow "gem mirror add failed; keeping existing sources"
            fi
        fi
    fi
}

npm_prefix_is_user_writable() {
    local prefix
    prefix=$(npm prefix -g 2>/dev/null || true)
    [ -n "$prefix" ] && [ -w "$prefix" ]
}

python_package_installed() {
    local pkg=$1
    python3 -m pip show "$pkg" >/dev/null 2>&1
}

# Detect a PEP 668 "externally-managed" interpreter (Homebrew/system python).
# mise-managed pythons are generally not marked, so this is usually false there.
python_externally_managed() {
    local marker
    marker=$(python3 -c 'import sysconfig,sys,os;print(os.path.join(sysconfig.get_path("stdlib",vars={"base":sys.prefix}),"EXTERNALLY-MANAGED"))' 2>/dev/null) || return 1
    [ -n "$marker" ] && [ -f "$marker" ]
}

# Install python packages into the user site when the active interpreter allows
# it. Do not bypass PEP 668 automatically: Homebrew/system pythons are
# externally-managed, and setup.sh should not opt users into
# --break-system-packages. Designed to run in a background subshell via
# track_background.
_dotfiles_pip_install_user() {
    if python_externally_managed; then
        yellow "skip python user packages on externally-managed python: $*"
        yellow "install pipx or activate a mise-managed python before rerunning setup"
        return 0
    fi

    python3 -m pip install --user "$@"
}

ruby_is_macos_system_ruby() {
    [ "$os" = "darwin" ] || return 1
    [ "$(command -v ruby 2>/dev/null || true)" = "/usr/bin/ruby" ]
}

gem_package_installed() {
    local pkg=$1
    gem list -i "^${pkg}$" >/dev/null 2>&1
}

install_user_language_packages() {
    local npm_packages=()
    local pkg

    if command_exists python3; then
        if python3 -m pip --version >/dev/null 2>&1; then
            # CLI entry-point tools go through pipx when available, which
            # isolates each in its own venv, survives python upgrades, and is
            # immune to PEP 668. We intentionally do not auto-install pynvim:
            # this nvim config has no Python provider dependency, and installing
            # provider libraries into an arbitrary active python is too implicit.
            local pipx_cli_tools=("bpython:bpython" "python-lsp-server:pylsp" "mycli:mycli" "cppman:cppman")
            local tool cmd
            if command_exists pipx; then
                for pkg in "${pipx_cli_tools[@]}"; do
                    tool=${pkg%%:*}
                    cmd=${pkg#*:}
                    if ! command_exists "$cmd" \
                        && ! pipx list 2>/dev/null | grep -qE "^   package ${tool} "; then
                        pipx install "$tool" || yellow "pipx install $tool failed"
                    fi
                done
                unset tool cmd
            else
                local _pip_missing=()
                for pkg in "${pipx_cli_tools[@]}"; do
                    tool=${pkg%%:*}
                    cmd=${pkg#*:}
                    command_exists "$cmd" || python_package_installed "$tool" || _pip_missing+=("$tool")
                done
                unset tool cmd
                [ "${#_pip_missing[@]}" -gt 0 ] \
                    && track_background _dotfiles_pip_install_user "${_pip_missing[@]}"
            fi

        else
            yellow "skip python user packages (python3 -m pip unavailable)"
        fi
    fi

    if command_exists npm; then
        if npm_prefix_is_user_writable; then
            command_exists bash-language-server || npm_packages+=("bash-language-server")
            command_exists docker-langserver || npm_packages+=("dockerfile-language-server-nodejs")

            if [ "${#npm_packages[@]}" -gt 0 ]; then
                track_background npm install -g "${npm_packages[@]}"
            fi
        else
            yellow "skip npm global packages (npm prefix is not user-writable)"
        fi
    fi

    if command_exists gem; then
        if ruby_is_macos_system_ruby; then
            yellow "skip ruby neovim provider gem (macOS system Ruby is too old)"
        elif ! gem_package_installed neovim; then
            track_background gem install --user-install neovim
        fi
    fi
}

install_zsh_plugins() {
    if ! command_exists zsh; then
        return 0
    fi

    # Clone the plugins we source directly into an XDG data dir — no
    # oh-my-zsh framework (and no curl|sh OMZ installer) required.
    local plugins_dir="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/plugins"
    ensure_git_clone https://github.com/zsh-users/zsh-autosuggestions "$plugins_dir/zsh-autosuggestions"
    ensure_git_clone https://github.com/zsh-users/zsh-syntax-highlighting.git "$plugins_dir/zsh-syntax-highlighting"
}

# Install herdr's stock claude hook script into ~/.claude.
# Symlinking is unsafe — herdr's installer overwrites the hook file in
# place, so a shared symlink would let one uninstall remove all of them.
install_herdr_integrations() {
    if ! command_exists herdr; then
        return 0
    fi

    red 'Init herdr integrations...'

    local dir dirs=("$HOME/.claude")
    for dir in "${dirs[@]}"; do
        if [ -d "$dir" ]; then
            CLAUDE_CONFIG_DIR="$dir" herdr integration install claude \
                || yellow "herdr integration install claude failed for $dir"
        fi
    done

    yellow 'Init herdr integrations finish.'
}

# Install tuios's official agent-state hook entries for the harnesses it
# supports natively. tuios reports richer state than its herdr-compat socket
# (done with a last-line summary, needs_input kinds, activity ring). qoder
# reports only the conversation id; its pane state keeps coming from tuios's
# screen rules.
# Symlinking is not involved — tuios rewrites settings in place, keeps a
# .tuios.bak of the first rewrite, and never touches entries it did not write.
install_tuios_integrations() {
    if ! command_exists tuios; then
        return 0
    fi

    red 'Init tuios integrations...'

    for harness_dir in "claude-code:.claude" "qoder:.qoder" "pi:.pi"; do
        harness="${harness_dir%%:*}"
        dir="$HOME/${harness_dir#*:}"
        if [ -d "$dir" ]; then
            tuios integration install "$harness" \
                || yellow "tuios integration install $harness failed"
        fi
    done

    yellow 'Init tuios integrations finish.'
}

# check_source_present <repo-path> — check-mode-only diagnostic for the repo
# sources this script links into $HOME. A missing source is reported separately
# from a missing/mismatched link (ensure_link reports the latter) so the two
# causes are not conflated. No-op outside check mode.
check_source_present() {
    [ "$MODE" = "check" ] || return 0
    [ -f "$1" ] && return 0
    yellow "check: missing source $1 (its link cannot resolve)"
    mark_check_failure
}

# ~/.reasonix mixes runtime data (sessions/, version-cache.json, .env)
# with user-managed config (config.toml), so we symlink only the file we own.
# The hand-written herdr hook adapter (settings.json + hooks/) was retired;
# tuios pane state for reasonix now comes from the shell wrapper in
# .config/shell/common.sh.
link_reasonix_config() {
    local src_dir="$script_path/.reasonix"
    [ -d "$src_dir" ] || return 0

    # Reasonix reads config.toml from ~/.reasonix/config.toml
    # (model/provider config, project overrides via ./reasonix.toml).
    # ensure_dir/ensure_link are read-only in check mode, so link state is
    # verified there too; a missing repo source is reported on top of it.
    check_source_present "$src_dir/config.toml"

    ensure_dir "$HOME/.reasonix"
    ensure_link "$src_dir/config.toml" "$HOME/.reasonix/config.toml"
}

# ~/.pi/agent mixes runtime data (sessions/, models-store.json, auth.json)
# with user-managed config (extensions/), so we symlink only the files we own
# and merge the extension list into pi's settings.json (which pi itself owns).
# models.json is a machine-local file: not tracked and not managed here.
link_pi_config() {
    local src_dir="$script_path/.pi"
    [ -d "$src_dir" ] || return 0

    # ensure_dir/ensure_link are read-only in check mode, so link state is
    # verified there too; a missing repo source is reported on top of it.
    check_source_present "$src_dir/agent/extensions/openrouter-slim.mjs"

    # Model-slimming extension: replaces pi's large built-in openrouter catalog
    # with only the models reasonix configures.
    ensure_dir "$HOME/.pi/agent"
    ensure_dir "$HOME/.pi/agent/extensions"
    ensure_link "$src_dir/agent/extensions/openrouter-slim.mjs" "$HOME/.pi/agent/extensions/openrouter-slim.mjs"

    # Register the extension in pi's settings.json without clobbering fields
    # pi owns (defaultModel, theme, packages, ...).
    local settings="$HOME/.pi/agent/settings.json"
    [ -f "$settings" ] || return 0
    if ! command_exists jq; then
        yellow "skip pi settings.json extensions merge: jq not installed"
        return 0
    fi

    ext_entry="./extensions/openrouter-slim.mjs"
    if jq -e --arg e "$ext_entry" '.extensions // [] | index($e)' "$settings" >/dev/null 2>&1; then
        return 0
    fi
    if [ "$DRY_RUN" = "1" ]; then
        yellow "[dry-run] would merge extensions entry into $settings"
        return 0
    fi

    merge_into_settings 'pi extensions' "$settings" \
        '.extensions = ((.extensions // []) + [$e])' \
        --arg e "$ext_entry" "$settings"
}

# ---------------------------------------------------------------------------
# jq merge helpers for agent-owned settings.json files. `mv` of a mktemp file
# would impose 0600 on the target, so write with `cat >` and record/restore
# the original mode.
# ---------------------------------------------------------------------------
settings_file_mode() {
    local file=$1 mode=""
    mode=$(stat -c '%a' "$file" 2>/dev/null) || true
    [ -n "$mode" ] || mode=$(stat -f '%Lp' "$file" 2>/dev/null) || true
    printf '%s\n' "${mode:-644}"
}

merge_into_settings() {
    # args: <label> <settings-file> <jq-program> [jq args & input files...]
    # The caller supplies the full jq input list (program + flags + files);
    # merge result is written back into <settings-file> in place.
    # check mode is read-only by contract; its jq state is verified by the
    # dedicated check_* helpers instead.
    local label=$1 settings=$2 prog=$3
    shift 3
    [ "$MODE" = "check" ] && return 0

    local tmp
    tmp="$(mktemp "${TMPDIR:-/tmp}/dotfiles-settings-merge.XXXXXX.json")"
    if jq "$prog" "$@" > "$tmp" 2>/dev/null; then
        if [ "$MODE" = "repair" ]; then
            local mode
            mode=$(settings_file_mode "$settings")
            cp -p "$settings" "${settings}.bak.${BACKUP_SUFFIX}" 2>/dev/null \
                || cp "$settings" "${settings}.bak.${BACKUP_SUFFIX}"
            chmod "$mode" "${settings}.bak.${BACKUP_SUFFIX}" 2>/dev/null || true
            yellow "backup $settings -> ${settings}.bak.${BACKUP_SUFFIX}"
        fi
        cat "$tmp" > "$settings"
        rm -f "$tmp"
        echo "$label merged into $settings"
    else
        rm -f "$tmp"
        yellow "$label merge failed; $settings left untouched"
    fi
}

# check_pi_settings_merge — read-only counterpart of link_pi_config's merge.
check_pi_settings_merge() {
    local settings="$HOME/.pi/agent/settings.json"
    [ -f "$settings" ] || return 0
    if ! command_exists jq; then
        yellow "check: cannot verify pi settings.json merge (jq not installed)"
        return 0
    fi
    if ! jq -e --arg e './extensions/openrouter-slim.mjs' \
        '.extensions // [] | index($e)' "$settings" >/dev/null 2>&1; then
        yellow "check: pi settings.json missing extensions entry"
        mark_check_failure
    fi
}

run_setup() {
    # `prune` only removes stale artifacts; it never creates links or installs.
    if [ "$MODE" = "prune" ]; then
        if section_requested "links"; then
            red 'Prune stale links...'
            prune_managed_links
            yellow 'Prune finish.'
        fi
        return 0
    fi

    if [ "$MODE" = "init" ] && [ "$DRY_RUN" != "1" ]; then
        init_submodules
    fi

    # ── links ──────────────────────────────────────────────────────────────
    if section_requested "links"; then
        link_top_level_dotfiles
        setup_gitconfig
        link_config_entries
        link_tmux_and_bin
        link_noctty_config
        link_noctty_terminfo
    fi

    # ── nvim ───────────────────────────────────────────────────────────────
    if section_requested "nvim"; then
        setup_neovim
    fi

    # ── agent link sections ────────────────────────────────────────────────
    # Read-only in check mode (ensure_link/ensure_dir no-op), preview-only in
    # dry-run. The herdr/tuios integration installers need their binaries, so
    # they run further down, after the package/release sections.
    if section_requested "herdr"; then
        link_reasonix_config
        link_pi_config
    fi

    # ── tuios ──────────────────────────────────────────────────────────────
    # check mode only reports install state (tuios integration status is
    # read-only); the installer itself runs after packages/releases below.
    if section_requested "tuios" && [ "$MODE" = "check" ]; then
        if command_exists tuios; then
            red 'Checking tuios integrations...'
            tuios integration status claude-code qoder pi || true
        fi
    fi

    # Report links left behind by config entries removed from this repo. These
    # are invisible to ensure_link (which only knows about live sources).
    if section_requested "links"; then
        if [ "$MODE" = "check" ]; then
            report_dangling_links
            check_pi_settings_merge
        fi
    fi

    # Repair owns links/config merges only. Installs and external integrations
    # belong to init; stale link deletion belongs to prune.
    [ "$MODE" = "repair" ] && return 0

    if [ "$MODE" = "check" ] || [ "$DRY_RUN" = "1" ]; then
        # In dry-run mode, list what the remaining install sections would do
        # without executing any of them. Link sections above already printed
        # their actions via ensure_link.
        if [ "$DRY_RUN" = "1" ]; then
            _dry_run_remaining
        fi
        return 0
    fi

    # ── brew / apt / entware / releases ────────────────────────────────────
    # The release installers write into ~/bin and mise may land there on a
    # fresh Linux box; expose the user bin dirs to the rest of this run so the
    # runtimes/package steps see what was just installed. macOS gets the same
    # effect from sync_brew_shellenv, so this stays Linux-only.
    if [ "$os" = "linux" ]; then
        export PATH="$HOME/bin:$HOME/.local/bin:$PATH"
    fi

    if [ "$os" = "darwin" ]; then
        if section_requested "brew"; then
            install_brew_if_needed
            sync_brew_shellenv
            install_missing_brew_packages
        fi
    else
        if section_requested "apt"; then
            install_apt_packages
        fi
        # WSL mirrors macOS with Homebrew on Linux (Linuxbrew): this is where
        # the tools apt lacks (gotags/rust) come from. Runs after apt so
        # linuxbrew's build deps are present. Generic Debian/Ubuntu and
        # Synology boxes stay on apt + releases.
        if is_wsl && section_requested "brew"; then
            install_brew_if_needed
            sync_brew_shellenv
            install_missing_brew_packages
        fi
        if section_requested "entware"; then
            install_entware_packages
        fi
        if section_requested "releases"; then
            install_linux_release_tools
            if ! install_neovim_release; then
                release_failed_tools+=("neovim")
            fi
        fi
        # WSL fonts mirror the macOS font casks; installed directly into
        # ~/.local/share/fonts (see install_wsl_fonts).
        if section_requested "fonts"; then
            install_wsl_fonts
        fi
    fi

    # ── runtimes ───────────────────────────────────────────────────────────
    if section_requested "runtimes"; then
        # Install configured runtimes before npm/pipx/gem packages that depend
        # on them. `mise install` is idempotent and exits quickly when versions
        # are already present.
        load_nvm_default_node
        if command_exists mise; then
            red 'Install mise runtimes...'
            mise install --yes
            load_nvm_default_node
        fi
    fi

    # ── mirrors ────────────────────────────────────────────────────────────
    if section_requested "mirrors"; then
        if [ "$os" = "darwin" ]; then
            configure_brew_mirrors
        else
            configure_apt_mirror
            # WSL with Linuxbrew: apply the same China brew mirrors as macOS.
            is_wsl && configure_brew_mirrors
        fi
        configure_package_mirrors
    fi

    # ── packages ───────────────────────────────────────────────────────────
    if section_requested "packages"; then
        install_user_language_packages
    fi

    # ── zsh ────────────────────────────────────────────────────────────────
    if section_requested "zsh"; then
        install_zsh_plugins
    fi

    # ── agent integrations (need the binaries from above) ──────────────────
    # Running after packages/releases means a fresh machine wires herdr/tuios
    # in the same run that installs them. Both installers are idempotent and
    # self-guard on the binary being present.
    if section_requested "herdr"; then
        install_herdr_integrations
    fi
    if section_requested "tuios"; then
        install_tuios_integrations
    fi
}

# Print a summary of what the install-time sections would do without running
# any of them. Called only in --dry-run mode after link sections have run.
_dry_run_remaining() {
    printf '\033[36m[dry-run]\033[0m Section summary (no changes made):\n'

    if [ "$os" = "darwin" ]; then
        if section_requested "brew"; then
            echo "  brew      — install Homebrew (if missing) + missing formulae/casks"
        fi
    else
        section_requested "apt"      && echo "  apt       — apt-get install missing packages + Neovim release"
        if is_wsl && section_requested "brew"; then
            echo "  brew      — install Linuxbrew (if missing) + WSL formulae"
        fi
        section_requested "entware"  && echo "  entware   — opkg install missing packages"
        section_requested "releases" && echo "  releases  — download GitHub release binaries → ~/bin"
        if is_wsl && section_requested "fonts"; then
            echo "  fonts     — install Hack Nerd Font + Sarasa Mono SC into ~/.local/share/fonts"
        fi
    fi

    section_requested "runtimes" && echo "  runtimes  — mise install --yes + nvm default node"
    section_requested "mirrors"  && echo "  mirrors   — configure Homebrew/apt + npm/pip/gem mirrors"
    section_requested "packages" && echo "  packages  — install npm/pipx/gem language packages"
    section_requested "zsh"      && echo "  zsh       — clone zsh plugin repos (autosuggestions, syntax-highlighting)"
    section_requested "herdr"    && echo "  herdr     — link agent configs/hooks (herdr integration install itself is skipped in dry-run)"
    section_requested "tuios"    && echo "  tuios     — tuios integration install for claude-code/qoder/pi (skipped in dry-run)"
    # The last `&&` list returns non-zero when its section is filtered out;
    # absorb it so `--dry-run --only <subset>` does not trip set -e.
    return 0
}

parse_args "$@"
run_setup

if [ "$DRY_RUN" = "1" ]; then
    yellow 'Dry run complete — no changes were made.'
    exit 0
fi

setup_failed=0
if ! wait_for_background_jobs; then
    red 'One or more background setup jobs failed.'
    setup_failed=1
fi

if [ "${#release_failed_tools[@]}" -ne 0 ]; then
    red "Failed release tools: ${release_failed_tools[*]}"
    setup_failed=1
fi
[ "$setup_failed" -eq 0 ] || exit 1

if [ "$MODE" = "check" ] && [ "$CHECK_FAILED" -ne 0 ]; then
    red 'Setup check detected mismatches.'
    exit 1
fi

end=$(date "+%s")
echo -e "\033[33mSetup (${MODE}) finish in $((end - begin)) seconds.\033[0m"
