#!/bin/bash
input=$(cat)

# Parse basic fields using grep/sed. The usage block below needs jq.
current_dir=$(echo "$input" | grep -o '"current_dir":"[^"]*"' | head -1 | sed 's/"current_dir":"//;s/"//')
used=$(echo "$input" | grep -o '"used_percentage":[0-9.]*' | grep -o '[0-9.]*$')
ctx_size=$(echo "$input" | grep -o '"context_window_size":[0-9]*' | grep -o '[0-9]*$')

# Derive display name from current_dir
dir_name=$(basename "$current_dir")

# Git branch info
git_info=""
if [ -n "$current_dir" ]; then
    branch=$(git -C "$current_dir" --no-optional-locks rev-parse --abbrev-ref HEAD 2>/dev/null)
    if [ -n "$branch" ]; then
        git_info=" $(printf '\033[0;35m')($branch)$(printf '\033[0m')"
    fi
fi


# Model name (extract tier from JSON input)
model_info=""
model_raw=$(echo "$input" | grep -o '"id":"[^"]*"' | head -1 | sed 's/"id":"//;s/"//')
if [ -z "$model_raw" ] && [ -n "$CLAUDE_MODEL" ]; then
    model_raw="$CLAUDE_MODEL"
fi
if [ -n "$model_raw" ]; then
    model_tier=$(echo "$model_raw" | grep -oiE 'opus|sonnet|haiku' | head -1)
    if [ -n "$model_tier" ]; then
        model_tier_cap=$(echo "$model_tier" | awk '{print toupper(substr($0,1,1)) tolower(substr($0,2))}')
        model_info=" $(printf '\033[38;5;240m')${model_tier_cap}$(printf '\033[0m')"
    fi
fi

# Context window usage bar
ctx_info=""
if [ -n "$used" ]; then
    used_int=$(printf "%.0f" "$used")
    if [ "$used_int" -le 50 ]; then
        ctx_color=$(printf '\033[32m')
    elif [ "$used_int" -le 80 ]; then
        ctx_color=$(printf '\033[33m')
    else
        ctx_color=$(printf '\033[31m')
    fi
    filled=$(( used_int / 10 ))
    empty=$(( 10 - filled ))
    bar=""
    for i in $(seq 1 $filled); do bar="${bar}█"; done
    for i in $(seq 1 $empty);  do bar="${bar}░"; done
    # Compute used/total tokens for display
    if [ -n "$ctx_size" ] && [ "$ctx_size" -gt 0 ]; then
        used_tokens=$(( ctx_size * used_int / 100 ))
        token_label="${used_int}%"
    else
        token_label="${used_int}%"
    fi
    ctx_info=" $(printf '\033[38;5;240m')|$(printf '\033[0m') ${ctx_color}${bar} ${token_label}$(printf '\033[0m')"
else
    if [ -n "$ctx_size" ] && [ "$ctx_size" -gt 0 ]; then
        token_label="0%"
    else
        token_label="0%"
    fi
    ctx_info=" $(printf '\033[38;5;240m')|$(printf '\033[0m') $(printf '\033[32m')░░░░░░░░░░ ${token_label}$(printf '\033[0m')"
fi

# Usage tracking: session, today, rolling 7 days. Budget alerts via env vars.
# CLAUDE_DAILY_BUDGET_USD, CLAUDE_WEEKLY_BUDGET_USD (0 or unset = no budget)
# CLAUDE_BUDGET_WARN_PCT (default 80)
usage_info=""
if command -v jq >/dev/null 2>&1; then
    session_id=$(echo "$input" | jq -r '.session_id // empty')
    cost=$(echo "$input" | jq -r '.cost.total_cost_usd // 0')
    model_id=$(echo "$input" | jq -r '.model.id // empty')
    usage_dir="$HOME/.claude/usage"
    ledger="$usage_dir/ledger.tsv"
    mkdir -p "$usage_dir" && touch "$ledger"
    today=$(date +%F)
    cutoff7=$(date -v-6d +%F 2>/dev/null || date -d '6 days ago' +%F)
    prune_before=$(date -v-45d +%F 2>/dev/null || date -d '45 days ago' +%F)

    if [ -n "$session_id" ]; then
        # Save the model name. The model-advisor hook reads it.
        if [ -n "$model_id" ] && [ "$(cat "$usage_dir/model.$session_id" 2>/dev/null)" != "$model_id" ]; then
            echo "$model_id" > "$usage_dir/model.$session_id"
        fi
        # Add only the new cost since the last update, to today's row.
        prev=$(awk -F'\t' -v s="$session_id" '$1==s{p+=$3} END{printf "%.6f", p+0}' "$ledger")
        delta=$(awk -v c="$cost" -v p="$prev" 'BEGIN{d=c-p; if (d>0.000001) printf "%.6f", d}')
        # Remove a stale lock (older than 1 minute).
        [ -d "$usage_dir/.lock" ] && find "$usage_dir/.lock" -maxdepth 0 -mmin +1 -exec rmdir {} \; 2>/dev/null
        if [ -n "$delta" ] && mkdir "$usage_dir/.lock" 2>/dev/null; then
            awk -F'\t' -v OFS='\t' -v s="$session_id" -v d="$today" -v x="$delta" -v cut="$prune_before" \
                '$2<cut{next} $1==s&&$2==d{$3+=x;f=1} {print} END{if(!f)print s,d,x}' \
                "$ledger" > "$ledger.tmp" && mv "$ledger.tmp" "$ledger"
            rmdir "$usage_dir/.lock"
        fi
    fi

    day_total=$(awk -F'\t' -v d="$today" '$2==d{t+=$3} END{printf "%.2f", t+0}' "$ledger")
    week_total=$(awk -F'\t' -v c="$cutoff7" '$2>=c{t+=$3} END{printf "%.2f", t+0}' "$ledger")
    sess_total=$(printf '%.2f' "$cost")

    budget_seg() {  # label total budget
        local label=$1 total=$2 budget=${3:-0} warn=${CLAUDE_BUDGET_WARN_PCT:-80} color mark="" pct
        if awk -v b="$budget" 'BEGIN{exit !(b>0)}'; then
            pct=$(awk -v t="$total" -v b="$budget" 'BEGIN{printf "%d", t*100/b}')
            if [ "$pct" -ge 100 ]; then color='\033[31m'; mark="⚠ "
            elif [ "$pct" -ge "$warn" ]; then color='\033[33m'; mark="⚠ "
            else color='\033[32m'; fi
            printf '%b%s%s $%s/$%s (%s%%)\033[0m' "$color" "$mark" "$label" "$total" "$budget" "$pct"
        else
            printf '\033[38;5;245m%s $%s\033[0m' "$label" "$total"
        fi
    }
    sep=$(printf ' \033[38;5;240m|\033[0m ')
    usage_info="$(printf '\033[38;5;245msess $%s\033[0m' "$sess_total")${sep}$(budget_seg day "$day_total" "${CLAUDE_DAILY_BUDGET_USD:-0}")${sep}$(budget_seg wk "$week_total" "${CLAUDE_WEEKLY_BUDGET_USD:-0}")"
fi

# AWS CodeArtifact login status
aws_info=""
auth_file="$HOME/.aws/.codeartifact_auth"
if [ -f "$auth_file" ]; then
    login_at=$(cat "$auth_file" 2>/dev/null | tr -d '[:space:]')
    now=$(date +%s)
    expires_at=$(( login_at + 43200 ))  # 12 hours = 43200 seconds
    if [ -n "$login_at" ] && [ "$expires_at" -gt "$now" ] 2>/dev/null; then
        remaining=$(( expires_at - now ))
        hours=$(( remaining / 3600 ))
        mins=$(( (remaining % 3600) / 60 ))
        if [ "$remaining" -le 3600 ]; then
            # Less than 1 hour — warn in yellow
            aws_info=" $(printf '\033[38;5;240m')|$(printf '\033[0m') $(printf '\033[33m')⛁ AWS ${hours}h${mins}m$(printf '\033[0m')"
        else
            aws_info=" $(printf '\033[38;5;240m')|$(printf '\033[0m') $(printf '\033[36m')⛁ AWS ✓"
        fi
    else
        # File exists but token expired
        aws_info=" $(printf '\033[38;5;240m')|$(printf '\033[0m') $(printf '\033[31m')⛁ AWS ✕$(printf '\033[0m')"
    fi
else
    aws_info=" $(printf '\033[38;5;240m')|$(printf '\033[0m') $(printf '\033[31m')⛁ AWS ✕$(printf '\033[0m')"
fi

printf "\n$(printf '\033[1;32m')➜$(printf '\033[0m') $(printf '\033[0;36m')%s$(printf '\033[0m')%s\n⠀\n%s%s%s\n⠀\n%s\n" "$dir_name" "$git_info" "$model_info" "$ctx_info" "$aws_info" "$usage_info"
