# ══════════════════════════════════════════════════════════════
#  PATH & PYTHON
# ══════════════════════════════════════════════════════════════

export PATH=$HOME/bin:/opt/homebrew/opt/python/libexec/bin:$(pyenv root)/shims:/usr/local/bin:$PATH

eval "$(pyenv init -)"



# ══════════════════════════════════════════════════════════════
#  OH-MY-ZSH
# ══════════════════════════════════════════════════════════════

export ZSH="$HOME/.oh-my-zsh"

ZSH_THEME="robbyrussell"

plugins=(git)

source $ZSH/oh-my-zsh.sh



# ══════════════════════════════════════════════════════════════
#  NODE (nvm, pnpm)
# ══════════════════════════════════════════════════════════════

# nvm
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"                    # This loads nvm
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion


# Automatically switch Node version when entering a directory with .nvmrc
autoload -U add-zsh-hook

load-nvmrc() {
  local nvmrc_path="$(nvm_find_nvmrc)"

  if [ -n "$nvmrc_path" ]; then
    local nvmrc_node_version=$(nvm version "$(cat "${nvmrc_path}")")

    if [ "$nvmrc_node_version" = "N/A" ]; then
      nvm install
    elif [ "$nvmrc_node_version" != "$(nvm version)" ]; then
      nvm use
    fi
  elif [ -n "$(PWD=$OLDPWD nvm_find_nvmrc)" ] && [ "$(nvm version)" != "$(nvm version default)" ]; then
    echo "Reverting to nvm default version"
    nvm use default
  fi
}

add-zsh-hook chpwd load-nvmrc
load-nvmrc


# pnpm
export PNPM_HOME="$HOME/.local/share/pnpm"
case ":$PATH:" in
  *":$PNPM_HOME:"*) ;;
  *) export PATH="$PNPM_HOME:$PATH" ;;
esac



# ══════════════════════════════════════════════════════════════
#  AWS
# ══════════════════════════════════════════════════════════════

# CodeArtifact login. Replace <ACCOUNT_ID> with your AWS account ID.
# (Also writes the login time for the status line.)
alias awsl="aws sso login && aws codeartifact login --tool npm --repository npm --domain ww-nonprod --domain-owner <ACCOUNT_ID> --region us-east-1 && date +%s > ~/.aws/.codeartifact_auth"
alias awslp="aws sso login --profile npm-publisher && aws codeartifact login --tool npm --repository npm --domain ww-nonprod --domain-owner <ACCOUNT_ID> --region us-east-1 --profile npm-publisher && date +%s > ~/.aws/.codeartifact_auth"


# EKS logins
alias aws-dev='aws sso login --profile eks-dev'
alias aws-staging='aws sso login --profile eks-staging'
alias aws-prod='aws sso login --profile eks-prod'



# ══════════════════════════════════════════════════════════════
#  GIT SHORTCUTS
# ══════════════════════════════════════════════════════════════

# Basics
alias g='git'
alias gs='git status'
alias ga='git add'
alias gaa='git add .'
alias gc='git commit -m'
alias gca='git commit --amend'
alias gp='git push'
alias gpl='git pull'
alias gf='git fetch'
alias gfo='git fetch origin'


# Branching
alias gb='git branch'
alias gba='git branch -a'
alias gbd='git branch -d'
alias gbD='git branch -D'
alias gco='git checkout'
alias gcob='git checkout -b'
alias gsw='git switch'
alias gswc='git switch -c'


# Log & Diff
alias gl='git log --oneline --graph --decorate'
alias gla='git log --oneline --graph --decorate --all'
alias gd='git diff'
alias gds='git diff --staged'


# Stash
alias gst='git stash'
alias gstp='git stash pop'
alias gstl='git stash list'


# Remote
alias gr='git remote -v'
alias grao='git remote add origin'


# Reset & Clean
alias grh='git reset HEAD'
alias grhh='git reset --hard HEAD'
alias gclean='git clean -fd'



# ══════════════════════════════════════════════════════════════
#  PATH (kept last so ~/.local/bin takes priority)
# ══════════════════════════════════════════════════════════════

export PATH="$HOME/.local/bin:$PATH"
