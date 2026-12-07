#!/bin/bash
# Claude Code status line. One line:
#   📁 dir | 🌿 branch | Model | ███░░░░░░░ 35% | ☀️ day | 📅 week | ☁️ AWS
input=$(cat)

RST=$'\033[0m'
GRN=$'\033[38;5;114m'; YEL=$'\033[38;5;215m'; RED=$'\033[38;5;204m'
CYN=$'\033[38;5;117m'; BLU=$'\033[38;5;111m'; PUR=$'\033[38;5;141m'
GRY=$'\033[38;5;250m'; DIM=$'\033[38;5;240m'; BAR_OFF=$'\033[38;5;238m'
SEP=$'\033[38;5;240m'" | ${RST}"

# Icons. Default: Nerd Font outline icons (needs a Nerd Font in your terminal).
# Set CLAUDE_STATUS_ICONS=emoji to use emoji instead.
# Built from bytes so this works in macOS bash 3.2.
if [ "${CLAUDE_STATUS_ICONS:-nerd}" = "emoji" ]; then
    DIR_ICON=$(printf '\xf0\x9f\x93\x81');   LEAF=$(printf '\xf0\x9f\x8c\xbf')
    SUN=$(printf '\xe2\x98\x80\xef\xb8\x8f'); CAL=$(printf '\xf0\x9f\x93\x85')
    CLOUD=$(printf '\xe2\x98\x81\xef\xb8\x8f'); WARN=$(printf '\xe2\x9a\xa0\xef\xb8\x8f')
else
    DIR_ICON=$(printf '\xee\xaa\x83')  # cod-folder U+EA83
    LEAF=$(printf '\xee\xb1\xaf')  # cod-git_branch U+EC6F
    SUN=$(printf '\xf3\xb1\xa8\xb0')  # md-calendar_today_outline U+F1A30
    CAL=$(printf '\xf3\xb1\xa8\xb4')  # md-calendar_week_outline U+F1A34
    CLOUD=$(printf '\xf3\xb0\x85\xa3')  # md-cloud_outline U+F0163
    WARN=$(printf '\xee\xa9\xac')  # cod-warning U+EA6C
fi

repeat() { local s="" i; for ((i = 0; i < $1; i++)); do s+="$2"; done; printf '%s' "$s"; }


# ── Directory and git branch ──────────────────────────────────
current_dir=$(echo "$input" | grep -o '"current_dir":"[^"]*"' | head -1 | sed 's/"current_dir":"//;s/"//')
dir_name=$(basename "$current_dir")

git_part=""
if [ -n "$current_dir" ]; then
    branch=$(git -C "$current_dir" --no-optional-locks rev-parse --abbrev-ref HEAD 2>/dev/null)
    [ -n "$branch" ] && git_part="${SEP}${PUR}${LEAF} ${branch}${RST}"
fi


# ── Model name ────────────────────────────────────────────────
model_name=""
command -v jq >/dev/null 2>&1 && model_name=$(echo "$input" | jq -r '.model.display_name // empty')
if [ -z "$model_name" ]; then
    model_raw=$(echo "$input" | grep -o '"id":"[^"]*"' | head -1 | sed 's/"id":"//;s/"//')
    [ -z "$model_raw" ] && model_raw="$CLAUDE_MODEL"
    model_name=$(echo "$model_raw" | grep -oiE 'opus|sonnet|haiku' | head -1 | awk '{print toupper(substr($0,1,1)) tolower(substr($0,2))}')
fi
model_part=""
[ -n "$model_name" ] && model_part="${SEP}${PUR}${model_name}${RST}"


# ── Context bar ───────────────────────────────────────────────
used=$(echo "$input" | grep -o '"used_percentage":[0-9.]*' | grep -o '[0-9.]*$')
used_int=0
[ -n "$used" ] && used_int=$(printf "%.0f" "$used")
[ "$used_int" -gt 100 ] && used_int=100
if [ "$used_int" -le 50 ]; then ctx_color=$GRN
elif [ "$used_int" -le 80 ]; then ctx_color=$YEL
else ctx_color=$RED; fi
filled=$(( used_int / 10 ))
ctx_part="${SEP}${ctx_color}$(repeat "$filled" '█')${BAR_OFF}$(repeat $(( 10 - filled )) '█')${ctx_color} ${used_int}%${RST}"


# ── Spend: today and last 7 days, with budget alerts ──────────
# Env vars: CLAUDE_DAILY_BUDGET_USD, CLAUDE_WEEKLY_BUDGET_USD (0 or unset = no budget)
#           CLAUDE_BUDGET_WARN_PCT (default 80)
usage_part=""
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

    budget_seg() {  # icon total budget
        local icon=$1 total=$2 budget=${3:-0} warn=${CLAUDE_BUDGET_WARN_PCT:-80} pct color
        if awk -v b="$budget" 'BEGIN{exit !(b>0)}'; then
            pct=$(awk -v t="$total" -v b="$budget" 'BEGIN{printf "%d", t*100/b}')
            if [ "$pct" -ge 100 ]; then color=$RED; icon="$WARN"
            elif [ "$pct" -ge "$warn" ]; then color=$YEL; icon="$WARN"
            else color=$GRN; fi
            printf '%s%s $%s/$%s%s' "$color" "$icon" "$total" "$budget" "$RST"
        else
            printf '%s%s $%s%s' "$GRY" "$icon" "$total" "$RST"
        fi
    }
    usage_part="${SEP}$(budget_seg "$SUN" "$day_total" "${CLAUDE_DAILY_BUDGET_USD:-0}")${SEP}$(budget_seg "$CAL" "$week_total" "${CLAUDE_WEEKLY_BUDGET_USD:-0}")"
fi


# ── AWS CodeArtifact login status ─────────────────────────────
auth_file="$HOME/.aws/.codeartifact_auth"
aws_part="${SEP}${RED}${CLOUD} AWS ✕${RST}"
if [ -f "$auth_file" ]; then
    login_at=$(tr -d '[:space:]' < "$auth_file" 2>/dev/null)
    now=$(date +%s)
    expires_at=$(( login_at + 43200 ))  # 12 hours
    if [ -n "$login_at" ] && [ "$expires_at" -gt "$now" ] 2>/dev/null; then
        remaining=$(( expires_at - now ))
        if [ "$remaining" -le 3600 ]; then
            aws_part="${SEP}${YEL}${CLOUD} AWS $(( remaining / 3600 ))h$(( (remaining % 3600) / 60 ))m${RST}"
        else
            aws_part="${SEP}${CYN}${CLOUD} AWS ✓${RST}"
        fi
    fi
fi


# ── Output ────────────────────────────────────────────────────
printf '%s%s %s%s%s%s%s%s%s\n' "$BLU" "$DIR_ICON" "$dir_name" "$RST" "$git_part" "$model_part" "$ctx_part" "$usage_part" "$aws_part"
