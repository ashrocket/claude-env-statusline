# claude-env-statusline

An environment-aware status line for [Claude Code](https://docs.anthropic.com/en/docs/claude-code) that turns **red when you're touching production** and **yellow for dev** — so you always know where Claude is operating.

![Local](https://img.shields.io/badge/LOCAL-brightgreen?style=flat-square)
![Docker](https://img.shields.io/badge/DOCKER-cyan?style=flat-square)
![Dev](https://img.shields.io/badge/DEV-yellow?style=flat-square)
![Prod](https://img.shields.io/badge/PROD-red?style=flat-square)

## Why

Claude Code runs bash commands on your behalf. When those commands target a production database or send SSM commands to prod instances, you should **know immediately** — not discover it after the fact.

This status line scans recent bash commands in the conversation transcript and detects which environment Claude is interacting with:

| Environment | Color  | Example triggers |
|-------------|--------|------------------|
| **PROD**    | Red    | `aws ssm --profile mycompany-prod`, `curl prod-api.example.com` |
| **DEV**     | Yellow | `aws ssm --profile mycompany-dev`, `curl dev-db.example.com` |
| **DOCKER**  | Cyan   | `docker exec`, `docker compose up` |
| **LOCAL**   | Green  | Everything else (default) |

Prod is checked first — if you're touching both dev and prod, the more dangerous label wins.

## What it looks like

```
PROD ↓45k ↑12k 67% $0.23     ← red, you're in the danger zone
DEV  ↓23k ↑8k  34% $0.11     ← yellow, caution
LOCAL ↓10k ↑3k  15% $0.04    ← green, safe at home
```

The status line also shows:
- **↓** input tokens consumed
- **↑** output tokens generated
- **%** context window usage (cyan → yellow → magenta as it fills)
- **$** session cost

## Install

```bash
# 1. Copy the script
mkdir -p ~/.claude/bin
cp statusline.sh ~/.claude/bin/statusline.sh
chmod +x ~/.claude/bin/statusline.sh

# 2. Tell Claude Code to use it
# Add to ~/.claude/settings.json:
#   { "statusLine": "~/.claude/bin/statusline.sh" }
#
# Or via the CLI:
claude config set statusLine '~/.claude/bin/statusline.sh'
```

## Configure

Open `statusline.sh` and edit the pattern variables near the top:

```bash
# Replace with your actual AWS profiles, instance IDs, and URLs
PROD_PATTERNS='(mycompany-prod|prod-api\.example\.com|prod-db\.example\.com)'
DEV_PATTERNS='(mycompany-dev|dev-api\.example\.com|dev-db\.example\.com)'
```

### Common patterns to add

**AWS profiles:**
```bash
PROD_PATTERNS='(mycompany-prod-admin|mycompany-production)'
```

**EC2 instance IDs** (useful for SSM commands):
```bash
PROD_PATTERNS='(mycompany-prod|i-0abc123def456|i-0789abc012def)'
```

**API/database URLs:**
```bash
PROD_PATTERNS='(api\.mycompany\.com|db\.mycompany\.com|prod\.internal)'
DEV_PATTERNS='(dev-api\.mycompany\.com|dev-db\.mycompany\.com|staging\.internal)'
```

**Kubernetes contexts:**
```bash
PROD_PATTERNS='(kubectl.*--context.*prod|KUBECONFIG.*prod)'
DEV_PATTERNS='(kubectl.*--context.*dev|kubectl.*--context.*staging)'
```

## How it works

1. Claude Code pipes JSON stats (tokens, cost, transcript path) to your status line script on every render
2. The script reads the conversation transcript file and greps the last 50 bash commands
3. It matches those commands against your environment patterns (prod first, then dev, then docker)
4. The detected environment label is prepended to the status line with the appropriate ANSI color

The detection is conservative — it only flags an environment if it finds an explicit match. No false positives.

## Requirements

- [Claude Code](https://docs.anthropic.com/en/docs/claude-code) CLI
- `jq` (for parsing the JSON input)
- `bash` 3.2+ (macOS default works fine)

## License

MIT
