# claude-env-statusline Review Coordination

## Scope
Full review of the claude-env-statusline repo: environment-aware status line for Claude Code.
3 files. Shell script.

## Agent Assignments
- **code-reviewer**: Owns "Review Findings" section. Code quality, edge cases, correctness.
- **code-simplifier**: Owns "Simplification Findings" section. Simplification opportunities in the shell script.
- **code-architect**: Owns "Architecture Assessment" section. Plugin conversion, distribution strategy.

## Key Questions
1. Is the shell script robust (handles edge cases, missing deps)?
2. Should this become a proper plugin?
3. How does the repo version compare to what's installed at ~/.claude/bin/statusline.sh?
4. Is the README accurate and complete?

## File Ownership: ALL agents are READ-ONLY for this review. No edits.

---

## Review Findings (code-reviewer)
_pending_

## Simplification Findings (code-simplifier)

### Repo vs Installed Version: Completely Different Scripts

The repo version (`statusline.sh`) and the installed version (`~/.claude/bin/statusline.sh`) are **entirely different scripts** with no shared code. They are not different versions of the same thing — they solve different problems:

| Aspect | Repo version | Installed version |
|--------|-------------|-------------------|
| Purpose | Environment detection (LOCAL/DEV/PROD/DOCKER) | Role display, project name, model, git branch |
| Detection method | Greps transcript file for bash commands | Reads role files from `~/.claude/roles/` |
| Color approach | ANSI escape codes (`\033[...m`) | `tput` semantic formatting |
| Output method | `echo -e` | `printf '%s\n'` |
| JSON fields used | `context_window`, `cost`, `transcript_path` | `cwd`, `model`, `git_branch`, `cost`, `context_window`, `session_id` |
| jq error handling | None (bare jq calls) | `2>/dev/null` on every jq call |

**Key question for the project:** Are these intended to be merged into one script, or is the repo version a standalone alternative? The README gives no indication that an existing statusline exists. This should be clarified.

### Simplification Opportunities in the Repo Script

#### 1. Six separate `jq` invocations where one suffices (lines 12-16)

Each line spawns a new `echo | jq` pipeline. This is the single biggest simplification opportunity. All five values can be extracted in one jq call:

```bash
eval $(echo "$input" | jq -r '
  "PERCENT_USED=\(.context_window.used_percentage // 0 | floor)"
  + " INPUT_TOKENS=\(.context_window.total_input_tokens // 0)"
  + " OUTPUT_TOKENS=\(.context_window.total_output_tokens // 0)"
  + " COST=\(.cost.total_cost_usd // 0)"
  + " TRANSCRIPT_PATH=\"\(.transcript_path // "")\"" ')
```

Or more safely using `read`:

```bash
read PERCENT_USED INPUT_TOKENS OUTPUT_TOKENS COST TRANSCRIPT_PATH < <(
  echo "$input" | jq -r '[
    (.context_window.used_percentage // 0 | floor),
    (.context_window.total_input_tokens // 0),
    (.context_window.total_output_tokens // 0),
    (.cost.total_cost_usd // 0),
    (.transcript_path // "")
  ] | @tsv'
)
```

This eliminates 4 subprocess spawns per status line render. Since statusline runs on every render cycle, this matters for responsiveness.

#### 2. Redundant `cut` for PERCENT_USED (line 12)

`cut -d'.' -f1` truncates the decimal, but jq can do this natively with `| floor` or `| round`. No need for a separate pipe stage.

#### 3. Two `sed` calls where one suffices (lines 50-51)

```bash
| sed 's/"command": "//' \
| sed 's/"$//')
```

Can be a single sed: `| sed 's/"command": "//; s/"$//'`

Or even better, this entire pipeline (lines 47-51) could be a single `jq` command if the transcript is valid JSON or JSONL, which would be more robust than the grep+sed chain. However, if the transcript is not strictly valid JSON (e.g., streaming partial writes), grep is the safer approach.

#### 4. Docker pattern is fragile (line 66)

`grep -Eq '^docker '` anchors to start-of-line, but the commands extracted on lines 47-51 may not start at column 0 — they could have leading whitespace depending on the JSON formatting. Consider `grep -Eq '(^|[[:space:]])docker '` or just `grep -Eq 'docker (exec|compose|run|build|push|pull)'` for more precise matching.

#### 5. `format_tokens` function could be inline (lines 92-99)

The function is called exactly twice and is trivial. It could be inlined without loss of clarity, though keeping it as a function is also perfectly reasonable. This is a minor point — the current approach is fine for readability.

#### 6. MAGENTA is defined but only used for context-usage color (line 22)

Not dead code per se, but the comment `# PROD` etc. annotations are missing for MAGENTA and WHITE. MAGENTA is used for the high-usage color ramp (line 89), WHITE for cost display (line 104). Adding comments would improve scannability:

```bash
MAGENTA='\033[1;95m'      # context >80%
WHITE='\033[1;97m'         # cost display
```

### No Dead Code or Unused Variables

Every defined variable is used. Every function is called. The script is lean. There are no orphaned code paths.

### Overall Assessment

The script is already short (104 lines) and reasonably clean. The highest-value simplification is consolidating the 5 jq calls into 1, which would reduce both line count and subprocess overhead. The two-sed-to-one-sed change is trivial but worth doing. The rest are minor polish items.

The script's complexity is proportional to what it does. I would not recommend aggressive simplification beyond the jq consolidation — the current structure (detect, case, format, output) is clear and easy to follow.

## Architecture Assessment (code-architect)
_pending_
