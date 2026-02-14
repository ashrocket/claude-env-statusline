#!/bin/bash
# Claude Code Environment-Aware Status Line
# Detects LOCAL, DOCKER, DEV, PROD contexts from recent bash commands
# and color-codes the status line accordingly.
#
# Install: cp statusline.sh ~/.claude/bin/statusline.sh && chmod +x ~/.claude/bin/statusline.sh
# Then in ~/.claude/settings.json: { "statusLine": "~/.claude/bin/statusline.sh" }

input=$(cat)

# Extract data from JSON input
PERCENT_USED=$(echo "$input" | jq -r '.context_window.used_percentage // 0' | cut -d'.' -f1)
INPUT_TOKENS=$(echo "$input" | jq -r '.context_window.total_input_tokens // 0')
OUTPUT_TOKENS=$(echo "$input" | jq -r '.context_window.total_output_tokens // 0')
COST=$(echo "$input" | jq -r '.cost.total_cost_usd // 0')
TRANSCRIPT_PATH=$(echo "$input" | jq -r '.transcript_path // ""')

# Colors (bright variants for dark terminal backgrounds)
WHITE='\033[1;97m'
YELLOW='\033[1;93m'       # DEV
CYAN='\033[1;96m'         # DOCKER
MAGENTA='\033[1;95m'
RED='\033[1;91m'          # PROD
GREEN='\033[1;92m'        # LOCAL
RESET='\033[0m'

# ─── CUSTOMIZE THESE PATTERNS ───────────────────────────────────────────
# Add your own AWS profiles, instance IDs, and URLs below.
# Prod patterns are checked first (highest priority = most dangerous).

PROD_PATTERNS='(mycompany-prod|prod-api\.example\.com|prod-db\.example\.com)'
DEV_PATTERNS='(mycompany-dev|dev-api\.example\.com|dev-db\.example\.com)'

# If you use specific EC2 instance IDs, add them to the patterns:
# PROD_PATTERNS='(mycompany-prod|i-0abc123|i-0def456|prod-api\.example\.com)'
# DEV_PATTERNS='(mycompany-dev|i-0111222|i-0333444|dev-api\.example\.com)'
# ────────────────────────────────────────────────────────────────────────

detect_environment() {
    if [ -z "$TRANSCRIPT_PATH" ] || [ ! -f "$TRANSCRIPT_PATH" ]; then
        echo "local"
        return
    fi

    # Scan last 50 bash commands from the conversation transcript
    local recent_commands
    recent_commands=$(grep -a '"tool": "Bash"' "$TRANSCRIPT_PATH" \
        | tail -50 \
        | grep -o '"command": "[^"]*"' \
        | sed 's/"command": "//' \
        | sed 's/"$//')

    # PROD — highest priority (most dangerous)
    if echo "$recent_commands" | grep -Eq "$PROD_PATTERNS"; then
        echo "prod"
        return
    fi

    # DEV
    if echo "$recent_commands" | grep -Eq "$DEV_PATTERNS"; then
        echo "dev"
        return
    fi

    # DOCKER
    if echo "$recent_commands" | grep -Eq '^docker '; then
        echo "docker"
        return
    fi

    echo "local"
}

ENV=$(detect_environment)

case "$ENV" in
    prod)   ENV_LABEL="PROD";   ENV_COLOR=$RED    ;;
    dev)    ENV_LABEL="DEV";    ENV_COLOR=$YELLOW  ;;
    docker) ENV_LABEL="DOCKER"; ENV_COLOR=$CYAN    ;;
    *)      ENV_LABEL="LOCAL";  ENV_COLOR=$GREEN   ;;
esac

# Context-usage color ramp
if [ "$PERCENT_USED" -lt 50 ]; then
    USAGE_COLOR=$CYAN
elif [ "$PERCENT_USED" -lt 80 ]; then
    USAGE_COLOR=$YELLOW
else
    USAGE_COLOR=$MAGENTA
fi

format_tokens() {
    local num=$1
    if [ "$num" -ge 1000 ]; then
        echo "$((num / 1000))k"
    else
        echo "$num"
    fi
}

IN_FMT=$(format_tokens "$INPUT_TOKENS")
OUT_FMT=$(format_tokens "$OUTPUT_TOKENS")

echo -e "${ENV_COLOR}${ENV_LABEL}${RESET} ${CYAN}↓${IN_FMT}${RESET} ${YELLOW}↑${OUT_FMT}${RESET} ${USAGE_COLOR}${PERCENT_USED}%${RESET} ${WHITE}\$${COST}${RESET}"
