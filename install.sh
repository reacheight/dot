#!/usr/bin/env bash
# Fedora Workstation bootstrap for this dotfiles repo.
set -euo pipefail

DOTFILES=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

GIT_NAME="Roman Mendaliev"
GIT_EMAIL="reacheight8@gmail.com"

LAZYGIT_REPO="jesseduffield/lazygit"
LAZYGIT_FALLBACK_VERSION="v0.67.0"

if [[ -t 1 ]]; then
  GREEN=$'\033[32m'
  YELLOW=$'\033[33m'
  RED=$'\033[31m'
  RESET=$'\033[0m'
else
  GREEN= YELLOW= RED= RESET=
fi

log() { printf '%s==>%s %s\n' "$GREEN" "$RESET" "$*"; }
warn() { printf '%s==>%s %s\n' "$YELLOW" "$RESET" "$*"; }
die() {
  printf '%serror:%s %s\n' "$RED" "$RESET" "$*" >&2
  exit 1
}

run_root() {
  if [[ ${EUID:-$(id -u)} -eq 0 ]]; then
    "$@"
  else
    sudo "$@"
  fi
}

require_fedora() {
  if [[ ! -f /etc/fedora-release ]]; then
    die "This script targets Fedora Workstation (dnf)."
  fi
  if [[ ${EUID:-$(id -u)} -eq 0 ]]; then
    die "Run ./install.sh as your user, not as root (it sudoes when needed)."
  fi
}

ensure_copr_plugin() {
  if dnf copr --help >/dev/null 2>&1; then
    return 0
  fi
  log "Installing dnf copr plugin"
  run_root dnf install -y dnf5-plugins || run_root dnf install -y dnf-plugins-core
}

enable_copr() {
  local name=$1
  if dnf copr list 2>/dev/null | grep -q "$name"; then
    return 0
  fi
  log "Enabling COPR $name"
  run_root dnf -y copr enable "$name"
}

link() {
  local path=$1
  local target=$2

  if [[ ! -e "$target" ]]; then
    die "Missing target: $target"
  fi

  mkdir -p "$(dirname "$path")"

  if [[ -L "$path" ]]; then
    local current
    current=$(readlink "$path")
    if [[ "$current" == "$target" ]]; then
      log "Already linked: $path"
      return 0
    fi
  fi

  if [[ -e "$path" || -L "$path" ]]; then
    local bak="${path}.bak.$(date +%Y%m%d%H%M%S)"
    mv "$path" "$bak"
    warn "Backed up: $path -> $bak"
  fi

  ln -s "$target" "$path"
  log "Linked: $path -> $target"
}

configure_git() {
  log "Setting git user.name, user.email, and delta pager"
  git config --global user.name "$GIT_NAME"
  git config --global user.email "$GIT_EMAIL"
  git config --global core.pager delta
  git config --global interactive.diffFilter "delta --color-only"
  git config --global delta.navigate true
}

install_packages() {
  ensure_copr_plugin

  # Ghostty is COPR-only on Fedora. yazi, and zoxide are not always
  # in the official repos, so enable their COPRs before the install transaction.
  enable_copr scottames/ghostty
  enable_copr lihaohong/yazi
  enable_copr atim/zoxide
  enable_copr wezfurlong/wezterm-nightly

  log "Installing nvim, ghostty, wezterm, fish, yazi, JetBrains Mono, and extras"
  run_root dnf install -y \
    neovim ghostty wezterm fish yazi git-delta \
    jetbrains-mono-fonts unzip curl fontconfig \
    ffmpeg-free jq poppler-utils fd-find ripgrep fzf zoxide wl-clipboard \
    dotnet-sdk-10.0

  # Fedora currently ships 7-Zip as `7zip`; older releases used `p7zip`.
  run_root dnf install -y 7zip || run_root dnf install -y p7zip p7zip-plugins

  local cmd
  for cmd in nvim ghostty wezterm fish yazi delta jq fd rg fzf zoxide ffmpeg wl-copy pdftotext; do
    command -v "$cmd" >/dev/null || die "$cmd is not on PATH after install"
  done
  command -v 7z >/dev/null || command -v 7za >/dev/null || die "7z is not on PATH after install"
}

latest_lazygit_tag() {
  curl -fsSL --retry 3 -o /dev/null -w '%{url_effective}' \
    "https://github.com/${LAZYGIT_REPO}/releases/latest" |
    grep -Po 'tag/\Kv[0-9.]+' || true
}

install_lazygit() {
  local tag
  tag=$(latest_lazygit_tag)
  if [[ -z "$tag" ]]; then
    tag=$LAZYGIT_FALLBACK_VERSION
    warn "Could not resolve the latest lazygit release, falling back to $tag"
  fi
  local version=${tag#v}

  local arch
  case "$(uname -m)" in
  x86_64) arch=x86_64 ;;
  aarch64) arch=arm64 ;;
  *) die "lazygit ships no prebuilt binary for $(uname -m)" ;;
  esac

  local installed=""
  if command -v lazygit >/dev/null 2>&1; then
    installed=$(lazygit --version 2>/dev/null | grep -Po '(?<!git )version=\K[0-9.]+') || true
  fi
  if [[ "$installed" == "$version" ]]; then
    log "lazygit $version already installed"
    return 0
  fi

  local url
  url="https://github.com/${LAZYGIT_REPO}/releases/download/${tag}/lazygit_${version}_linux_${arch}.tar.gz"
  if [[ -n "$installed" ]]; then
    log "Upgrading lazygit: $installed -> $version"
  else
    log "Installing lazygit $version"
  fi

  local tmp
  tmp=$(mktemp -d)
  curl -fL --retry 3 -o "$tmp/lazygit.tar.gz" "$url"
  tar -xzf "$tmp/lazygit.tar.gz" -C "$tmp" lazygit
  run_root install -m 0755 "$tmp/lazygit" /usr/local/bin/lazygit
  rm -rf "$tmp"

  command -v lazygit >/dev/null || die "lazygit is not on PATH after install"
}

install_fisher_plugins() {
  local fishfile="$DOTFILES/fish/fishfile"
  if [[ ! -s "$fishfile" ]]; then
    warn "No fish/fishfile in the repo; capture your plugins with: fisher list > fishfile"
    return 0
  fi

  if ! fish -c 'type -q fisher' >/dev/null 2>&1; then
    log "Installing fisher"
    fish -c 'curl -sL https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish | source && fisher install jorgebucaran/fisher'
  fi

  log "Installing fisher plugins from fish/fishfile"
  fish -c 'fisher install (cat -)' <"$fishfile"
}

install_maple_nf() {
  local dest="$HOME/.local/share/fonts/maple-mono-nf"
  local url="https://github.com/subframe7536/maple-font/releases/latest/download/MapleMono-NF.zip"

  if fc-list 2>/dev/null | grep -qi "Maple Mono NF"; then
    log "Maple Mono NF already installed"
    return 0
  fi

  log "Installing Maple Mono NF"
  local tmp
  tmp=$(mktemp -d)
  curl -fL --retry 3 -o "$tmp/MapleMono-NF.zip" "$url"
  mkdir -p "$dest"
  unzip -oq "$tmp/MapleMono-NF.zip" -d "$dest"
  rm -rf "$tmp"
  fc-cache -f "$HOME/.local/share/fonts"
}

set_login_shell_fish() {
  local fish_path
  fish_path=$(command -v fish) || die "fish not found"
  local current
  current=$(getent passwd "$(id -un)" | cut -d: -f7)
  if [[ "$current" == "$fish_path" ]]; then
    log "Login shell already fish"
    return 0
  fi
  if [[ -f /etc/shells ]] && ! grep -qx "$fish_path" /etc/shells; then
    log "Adding $fish_path to /etc/shells"
    printf '%s\n' "$fish_path" | run_root tee -a /etc/shells >/dev/null
  fi
  log "Setting login shell to fish (takes effect on next login)"
  run_root usermod --shell "$fish_path" "$(id -un)"
}

link_configs() {
  log "Linking nvim, lazygit, ghostty, wezterm, and fish configs"
  link "$HOME/.config/nvim" "$DOTFILES/nvim"
  link "$HOME/.config/lazygit" "$DOTFILES/lazygit"
  link "$HOME/.config/ghostty" "$DOTFILES/ghostty"
  link "$HOME/.config/wezterm" "$DOTFILES/wezterm"
  # Link only config.fish so fish can still write fish_variables locally.
  link "$HOME/.config/fish/config.fish" "$DOTFILES/fish/config.fish"
  link "$HOME/.config/yazi" "$DOTFILES/yazi"
}

main() {
  require_fedora
  configure_git
  install_packages
  install_lazygit
  install_fisher_plugins
  install_maple_nf
  set_login_shell_fish
  link_configs
  log "Done."
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
