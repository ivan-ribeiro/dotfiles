#!/bin/bash
# UserPromptSubmit hook. Warns when a small task may not need a large model.
# It uses simple keyword rules. It can be wrong. It never blocks the prompt.
command -v jq >/dev/null 2>&1 || exit 0
input=$(cat)
prompt=$(echo "$input" | jq -r '.prompt // empty')
session_id=$(echo "$input" | jq -r '.session_id // empty')
[ -n "$prompt" ] && [ -n "$session_id" ] || exit 0

usage_dir="$HOME/.claude/usage"
model=$(cat "$usage_dir/model.$session_id" 2>/dev/null)
[ -n "$model" ] || exit 0   # model not known yet

# Rank the current model: heavy, mid or light.
case "$model" in
    *opus*|*fable*|*mythos*) tier=heavy ;;
    *sonnet*) tier=mid ;;
    *) exit 0 ;;
esac

complex_re='architect|design|refactor|debug|investigat|root cause|why |plan|migrat|security|performance|trade-?off|review|across|multiple|entire|whole|implement|build|optimi[sz]e|race condition|rewrite'
simple_re='typo|rename|format|lint|commit message|add (a )?comment|what does|explain (this|that)|summari[sz]e|translate|convert|sort |git (status|diff|log)|list |show me|fix (the )?(import|indent|spelling)'

len=${#prompt}
shopt -s nocasematch
if [[ "$prompt" =~ $complex_re ]] || [ "$len" -gt 200 ] || ! [[ "$prompt" =~ $simple_re ]]; then
    exit 0
fi

# Warn at most once every 10 minutes.
stamp="$usage_dir/advisor.last"
now=$(date +%s)
last=$(cat "$stamp" 2>/dev/null || echo 0)
[ $(( now - last )) -ge 600 ] || exit 0
echo "$now" > "$stamp"

if [ "$tier" = heavy ]; then
    msg="Model hint: this looks like a small task. A smaller model may work. Try /model sonnet."
else
    msg="Model hint: this looks like a very small task. Try /model haiku."
fi
jq -n --arg m "$msg" '{systemMessage: $m}'
