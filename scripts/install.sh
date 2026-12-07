#!/usr/bin/env bash
# Safe to run more than once.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PKG_DIR="$REPO_DIR/dotfiles"
BACKUP_DIR="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"

echo "Installing packages..."
case "$(uname -s)" in
  Darwin)
    command -v brew >/dev/null || { echo "Install Homebrew first: https://brew.sh"; exit 1; }
    brew bundle --file="$REPO_DIR/Brewfile"
    ;;
  Linux)
    sudo apt-get update
    sudo apt-get install -y jq vim git curl zsh stow
    sudo apt-get clean
    ;;
  *)
    echo "Unsupported OS: $(uname -s)"; exit 1
    ;;
esac

# oh-my-zsh. KEEP_ZSHRC stops it from replacing .zshrc.
if [ ! -d "$HOME/.oh-my-zsh" ]; then
  echo "Installing oh-my-zsh..."
  RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
fi
ZSH_CUSTOM="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"
clone_plugin() { [ -d "$ZSH_CUSTOM/plugins/$1" ] || git clone --depth 1 "https://github.com/$2.git" "$ZSH_CUSTOM/plugins/$1"; }
clone_plugin zsh-autosuggestions zsh-users/zsh-autosuggestions
clone_plugin zsh-syntax-highlighting zsh-users/zsh-syntax-highlighting

# Move existing real files out of the way. Stow will not overwrite them.
echo "Linking dotfiles..."
(
  cd "$PKG_DIR"
  find . -type f ! -name .DS_Store | while IFS= read -r f; do
    rel="${f#./}"
    target="$HOME/$rel"
    if [ -e "$target" ] && [ ! -L "$target" ]; then
      mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
      mv "$target" "$BACKUP_DIR/$rel"
      echo "  Backed up $target to $BACKUP_DIR/$rel"
    fi
  done
)
# --no-folding links single files. It keeps ~/.claude a real folder,
# so Claude session data stays out of the repo.
stow --no-folding --restow --ignore='\.DS_Store' -d "$REPO_DIR" -t "$HOME" dotfiles

# Private local settings. Never overwrite an existing file.
[ -f "$HOME/.zshrc.local" ] || cp "$REPO_DIR/templates/zshrc.local.example" "$HOME/.zshrc.local"

# Secret scanning before each commit.
if command -v pre-commit >/dev/null; then (cd "$REPO_DIR" && pre-commit install); fi

# Claude Code
if command -v claude >/dev/null; then
  echo "Installing Claude Code..."
  claude install
else
  echo "Claude Code is not installed. Skipping 'claude install'."
fi

echo "Done! Edit ~/.zshrc.local to set your budgets and AWS account ID."
