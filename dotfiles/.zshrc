export PATH=$HOME/bin:$HOME/.local/bin:/usr/local/bin:$PATH

# Path to your oh-my-zsh installation.
export ZSH="$HOME/.oh-my-zsh"

# Theme
ZSH_THEME="robbyrussell"

# Plugins. Add a plugin only if it is installed. Syntax highlighting must be last.
plugins=(git)
for p in zsh-autosuggestions zsh-syntax-highlighting; do
  [ -d "$ZSH/custom/plugins/$p" ] && plugins+=("$p")
done

source $ZSH/oh-my-zsh.sh

# Editor
export EDITOR="code --wait"

# Aliases
# claude-prune deletes the logs that ccusage reads. The usage ledger is not deleted.
claude-prune() {
  read -q "REPLY?Delete ALL Claude session logs? [y/N] " && { echo; find ~/.claude/projects -name "*.jsonl" -delete && echo "Claude sessions pruned."; } || echo "\nCancelled."
}
alias cc-day='npx ccusage@latest daily'
alias cc-week='npx ccusage@latest weekly'
alias cc-ledger='column -t -s$'"'"'\t'"'"' ~/.claude/usage/ledger.tsv'

# Optional tools. Each one loads only if installed.
command -v zoxide >/dev/null && eval "$(zoxide init zsh)"
command -v fzf >/dev/null && source <(fzf --zsh 2>/dev/null)

# Machine-specific and private settings. This file is not in the repo.
[ -f ~/.zshrc.local ] && source ~/.zshrc.local
