# dotfiles

Personal shell, git and Claude Code settings.

## Install

    git clone https://github.com/ivan-ribeiro/dotfiles.git ~/Development/dotfiles
    ~/Development/dotfiles/scripts/install.sh

The script is safe to run again. It does these steps:

1. Installs packages (Homebrew on macOS, apt on Linux).
2. Installs oh-my-zsh and two plugins.
3. Moves existing real files to `~/.dotfiles-backup/<time>/`.
4. Links files from `dotfiles/` into `$HOME` with GNU Stow.
5. Creates `~/.zshrc.local` from `templates/zshrc.local.example` if it is missing.

Each linked file points into this repo. Edit either path. Then commit and push.
On another machine, run `git pull`.

## Layout

- `dotfiles/` - files that Stow links into `$HOME`
- `templates/` - files you copy and fill in. Not linked.
- `scripts/` - install script

## Claude Code usage tracking

The status line shows session, daily and 7-day spend. It keeps a ledger in
`~/.claude/usage/ledger.tsv`. The ledger is local and is not committed.
Set budgets in `~/.zshrc.local`:

    export CLAUDE_DAILY_BUDGET_USD=10
    export CLAUDE_WEEKLY_BUDGET_USD=40
    export CLAUDE_BUDGET_WARN_PCT=80

Costs are estimates from Claude Code. Check the Console for the real bill.
Use `cc-day` and `cc-week` for reports from session logs (ccusage).

The `model-advisor` hook shows a hint when a short prompt looks simple and the
current model is large. It uses keyword rules and can be wrong.
