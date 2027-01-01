#!/bin/bash
# Claude Code status line
# Shows (line 1): model name and effort | CC version | inverted context-usage
# bar | weekly usage limit
# Shows (line 2, git repos only): worktree | git branch, changed files,
# unpushed commits
# The JSON has decimal points, which printf rejects in a locale with commas
LC_NUMERIC=C
input=$(cat)

model=$(echo "$input" | jq -r '.model.display_name')
version=$(echo "$input" | jq -r '.version')
# Absent for models without reasoning effort
effort=$(echo "$input" | jq -r '.effort.level // empty')
cwd=$(echo "$input" | jq -r '.workspace.current_dir')
remaining=$(echo "$input" | jq -r '.context_window.remaining_percentage // empty')
# Absent before the first reply of a session
week_used=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty')
week_resets=$(echo "$input" | jq -r '.rate_limits.seven_day.resets_at // empty')

branch=$(git -C "$cwd" --no-optional-locks branch --show-current 2> /dev/null)
toplevel=$(git -C "$cwd" --no-optional-locks rev-parse --show-toplevel 2> /dev/null)
worktree=""
[ -n "$toplevel" ] && worktree=$(basename "$toplevel")
changed=0
unpushed=0
if [ -n "$toplevel" ]; then
    changed=$(git -C "$cwd" --no-optional-locks status --porcelain 2> /dev/null | wc -l)
    # The first fails without an upstream branch, as before the first push.
    # Then those count that are on no branch of a remote, if there is a remote
    unpushed=$(git -C "$cwd" rev-list --count '@{upstream}..HEAD' 2> /dev/null ||
        { [ -n "$(git -C "$cwd" remote)" ] &&
            git -C "$cwd" rev-list --count HEAD --not --remotes 2> /dev/null; } || echo 0)
fi

RESET='\033[0m'
GREEN='\033[1;92m'
YELLOW='\033[1;93m'
RED='\033[1;91m'
GREEN_DIM='\033[2;32m'
YELLOW_DIM='\033[2;33m'
RED_DIM='\033[2;31m'
DIM='\033[2m'
MAGENTA='\033[1;95m'
CYAN='\033[1;96m'
BLUE='\033[1;94m'
CC_TERRACOTTA='\033[1;38;2;217;119;87m'
GIT_RED='\033[1;38;2;240;81;51m'

branch_icon=$'⎇'
worktree_icon=$'🌲'

bar_width=10
if [ -n "$remaining" ]; then
    rem_int=$(printf '%.0f' "$remaining")
    filled=$(((rem_int * bar_width + 50) / 100))
    [ "$filled" -gt "$bar_width" ] && filled=$bar_width
    [ "$filled" -lt 0 ] && filled=0
    empty=$((bar_width - filled))

    if [ "$rem_int" -gt 50 ]; then
        color=$GREEN
        color_dim=$GREEN_DIM
    elif [ "$rem_int" -ge 20 ]; then
        color=$YELLOW
        color_dim=$YELLOW_DIM
    else
        color=$RED
        color_dim=$RED_DIM
    fi

    block_char=$'█'
    shade_char=$'░'
    bar_filled=""
    i=0
    while [ "$i" -lt "$filled" ]; do
        bar_filled="${bar_filled}${block_char}"
        i=$((i + 1))
    done
    bar_empty=""
    i=0
    while [ "$i" -lt "$empty" ]; do
        bar_empty="${bar_empty}${shade_char}"
        i=$((i + 1))
    done

    ctx_display="[${color}${bar_filled}${RESET}${color_dim}${bar_empty}${RESET}] ${color}${rem_int}%${RESET}"
else
    ctx_display="${DIM}ctx n/a${RESET}"
fi

week_display=""
if [ -n "$week_used" ]; then
    week_int=$(printf '%.0f' "$week_used")
    if [ "$week_int" -lt 50 ]; then
        week_color=$GREEN
    elif [ "$week_int" -le 80 ]; then
        week_color=$YELLOW
    else
        week_color=$RED
    fi
    week_display=" ${DIM}|${RESET} 7d ${week_color}${week_int}% used${RESET}"

    if [ -n "$week_resets" ]; then
        left=$((${week_resets%.*} - $(date +%s)))
        if [ "$left" -ge 86400 ]; then
            week_display="${week_display} ${DIM}($((left / 86400))d$((left % 86400 / 3600))h)${RESET}"
        elif [ "$left" -gt 0 ]; then
            week_display="${week_display} ${DIM}($((left / 3600))h$((left % 3600 / 60))m)${RESET}"
        fi
    fi
fi

model_display="${CYAN}${model}${RESET}"
[ -n "$effort" ] && model_display="${model_display} ${YELLOW}${effort}${RESET}"

line1="${CC_TERRACOTTA}CLAUDE${RESET} ${model_display} ${DIM}|${RESET}${BLUE}v${version}${RESET} ${DIM}|${RESET} ${ctx_display}${week_display}"
printf "%b\n" "$line1"

if [ -n "$toplevel" ]; then
    line2=""
    if [ -n "$worktree" ]; then
        line2="${YELLOW}${worktree_icon} ${worktree}${RESET}"
    fi
    if [ -n "$branch" ]; then
        if [ -n "$line2" ]; then
            line2="${line2} ${DIM}|${RESET} ${MAGENTA}${branch_icon}  ${branch}${RESET}"
        else
            line2="${MAGENTA}${branch_icon}  ${branch}${RESET}"
        fi
    fi
    [ "$changed" -gt 0 ] && line2="${line2} ${YELLOW}●${changed}${RESET}"
    [ "$unpushed" -gt 0 ] && line2="${line2} ${CYAN}↑${unpushed}${RESET}"
    [ -n "$line2" ] && printf "%b\n" "${GIT_RED}GIT${RESET} ${line2}"
fi
