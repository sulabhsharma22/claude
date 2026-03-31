#!/usr/bin/env bash
set -euo pipefail

# Claude Code Installer
# Usage: curl -fsSL https://claude.ai/install.sh | bash

VERSION="latest"
PACKAGE="@anthropic-ai/claude-code"
MIN_NODE_VERSION=18

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m' # No Color

info()    { printf "${BLUE}info${NC}  %s\n" "$*"; }
success() { printf "${GREEN}ok${NC}    %s\n" "$*"; }
warn()    { printf "${YELLOW}warn${NC}  %s\n" "$*" >&2; }
error()   { printf "${RED}error${NC} %s\n" "$*" >&2; }

# ---------------------------------------------------------------------------
# OS / arch detection
# ---------------------------------------------------------------------------
detect_os() {
  case "$(uname -s)" in
    Linux*)   echo "linux" ;;
    Darwin*)  echo "macos" ;;
    CYGWIN*|MINGW*|MSYS*) echo "windows" ;;
    *) echo "unknown" ;;
  esac
}

detect_arch() {
  case "$(uname -m)" in
    x86_64|amd64)  echo "x64" ;;
    arm64|aarch64) echo "arm64" ;;
    armv7l)        echo "arm" ;;
    *)             echo "unknown" ;;
  esac
}

OS=$(detect_os)
ARCH=$(detect_arch)

info "Detected OS: ${OS}, arch: ${ARCH}"

if [[ "$OS" == "unknown" || "$ARCH" == "unknown" ]]; then
  error "Unsupported platform: $(uname -s) / $(uname -m)"
  exit 1
fi

# ---------------------------------------------------------------------------
# Check for Node.js
# ---------------------------------------------------------------------------
check_node() {
  if ! command -v node &>/dev/null; then
    return 1
  fi
  local ver
  ver=$(node --version 2>/dev/null | sed 's/v//' | cut -d. -f1)
  [[ "$ver" -ge "$MIN_NODE_VERSION" ]]
}

install_node() {
  info "Node.js >= ${MIN_NODE_VERSION} not found. Attempting to install via nvm..."

  # Try nvm
  if command -v nvm &>/dev/null || [[ -s "$HOME/.nvm/nvm.sh" ]]; then
    # shellcheck source=/dev/null
    [[ -s "$HOME/.nvm/nvm.sh" ]] && source "$HOME/.nvm/nvm.sh"
    nvm install --lts
    nvm use --lts
    return 0
  fi

  # Try system package manager
  if command -v apt-get &>/dev/null; then
    info "Installing Node.js via apt..."
    curl -fsSL https://deb.nodesource.com/setup_lts.x | sudo -E bash -
    sudo apt-get install -y nodejs
  elif command -v brew &>/dev/null; then
    info "Installing Node.js via Homebrew..."
    brew install node
  elif command -v dnf &>/dev/null; then
    info "Installing Node.js via dnf..."
    sudo dnf install -y nodejs
  elif command -v yum &>/dev/null; then
    info "Installing Node.js via yum..."
    curl -fsSL https://rpm.nodesource.com/setup_lts.x | sudo bash -
    sudo yum install -y nodejs
  elif command -v pacman &>/dev/null; then
    info "Installing Node.js via pacman..."
    sudo pacman -Sy --noconfirm nodejs npm
  else
    error "Cannot install Node.js automatically."
    error "Please install Node.js ${MIN_NODE_VERSION}+ from https://nodejs.org and re-run this script."
    exit 1
  fi
}

if ! check_node; then
  install_node
  if ! check_node; then
    error "Node.js installation failed or version is still below ${MIN_NODE_VERSION}."
    error "Please install Node.js ${MIN_NODE_VERSION}+ manually: https://nodejs.org"
    exit 1
  fi
fi

NODE_VER=$(node --version)
success "Node.js ${NODE_VER} found."

# ---------------------------------------------------------------------------
# Check for a package manager (npm / pnpm / yarn)
# ---------------------------------------------------------------------------
if command -v npm &>/dev/null; then
  PKG_MGR="npm"
  INSTALL_CMD="npm install -g"
elif command -v pnpm &>/dev/null; then
  PKG_MGR="pnpm"
  INSTALL_CMD="pnpm add -g"
elif command -v yarn &>/dev/null; then
  PKG_MGR="yarn"
  INSTALL_CMD="yarn global add"
else
  error "No supported package manager found (npm, pnpm, or yarn)."
  exit 1
fi

info "Using package manager: ${PKG_MGR}"

# ---------------------------------------------------------------------------
# Install Claude Code
# ---------------------------------------------------------------------------
printf "\n${BOLD}Installing Claude Code...${NC}\n\n"

# Determine if sudo is needed for global npm installs
NPM_PREFIX=$(npm config get prefix 2>/dev/null || true)
if [[ "$PKG_MGR" == "npm" && -n "$NPM_PREFIX" && ! -w "$NPM_PREFIX" ]]; then
  warn "npm prefix ${NPM_PREFIX} is not writable by current user — using sudo."
  INSTALL_CMD="sudo $INSTALL_CMD"
fi

if ! $INSTALL_CMD "${PACKAGE}@${VERSION}"; then
  error "Failed to install ${PACKAGE}."
  exit 1
fi

# ---------------------------------------------------------------------------
# Verify installation
# ---------------------------------------------------------------------------
if ! command -v claude &>/dev/null; then
  # npm global bin may not be in PATH yet
  NPM_BIN=$(npm bin -g 2>/dev/null || npm prefix -g 2>/dev/null)/bin
  if [[ -x "${NPM_BIN}/claude" ]]; then
    warn "'claude' is not in your PATH."
    warn "Add the following to your shell profile (~/.bashrc, ~/.zshrc, etc.):"
    warn "  export PATH=\"${NPM_BIN}:\$PATH\""
  else
    error "Installation appeared to succeed but 'claude' binary was not found."
    exit 1
  fi
else
  CLAUDE_VER=$(claude --version 2>/dev/null || echo "unknown")
  printf "\n"
  success "Claude Code ${CLAUDE_VER} installed successfully!"
  printf "\n"
  printf "  Run ${BOLD}claude${NC} to get started.\n"
  printf "  Docs: https://docs.anthropic.com/claude-code\n\n"
fi
