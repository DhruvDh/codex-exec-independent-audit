#!/usr/bin/env bash
set -Eeuo pipefail

usage() {
  cat <<'USAGE'
Run an independent final audit with `codex exec`.

Required:
  --task-file PATH              Markdown file containing the user-visible task, acceptance criteria,
                                parent-side checks, and known limitations.

Optional:
  --out-dir PATH                Directory for audit artifacts. Defaults to
                                .codex/audits/<UTC timestamp> under the repo root.
  --test-command CMD            Recommended command the auditor may run. Repeatable.
  --extra-context-file PATH     Additional file to copy into the audit input packet. Repeatable.
  --model MODEL                 Pass a model override to `codex exec`.
  --sandbox POLICY              read-only | workspace-write.
                                Defaults to workspace-write in scratch mode and read-only in no-scratch mode.
  --no-scratch                  Run auditor in the current repo instead of a disposable worktree.
  --keep-scratch                Keep the disposable worktree for inspection.
  -h, --help                    Show this help.

Default behavior creates a disposable worktree at HEAD, applies the current tracked diff,
copies untracked non-ignored files, runs the auditor there, and writes the final structured
report to the requested output directory.
USAGE
}

TASK_FILE=""
OUT_DIR=""
MODEL=""
SANDBOX=""
USE_SCRATCH=1
KEEP_SCRATCH=0
TEST_COMMANDS=()
EXTRA_CONTEXT_FILES=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --task-file)
      [[ $# -ge 2 ]] || { echo "Missing value for --task-file" >&2; exit 2; }
      TASK_FILE="$2"
      shift 2
      ;;
    --out-dir)
      [[ $# -ge 2 ]] || { echo "Missing value for --out-dir" >&2; exit 2; }
      OUT_DIR="$2"
      shift 2
      ;;
    --test-command)
      [[ $# -ge 2 ]] || { echo "Missing value for --test-command" >&2; exit 2; }
      TEST_COMMANDS+=("$2")
      shift 2
      ;;
    --extra-context-file)
      [[ $# -ge 2 ]] || { echo "Missing value for --extra-context-file" >&2; exit 2; }
      EXTRA_CONTEXT_FILES+=("$2")
      shift 2
      ;;
    --model)
      [[ $# -ge 2 ]] || { echo "Missing value for --model" >&2; exit 2; }
      MODEL="$2"
      shift 2
      ;;
    --sandbox)
      [[ $# -ge 2 ]] || { echo "Missing value for --sandbox" >&2; exit 2; }
      SANDBOX="$2"
      shift 2
      ;;
    --no-scratch)
      USE_SCRATCH=0
      shift
      ;;
    --keep-scratch)
      KEEP_SCRATCH=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if [[ -z "$TASK_FILE" ]]; then
  echo "--task-file is required" >&2
  usage >&2
  exit 2
fi

if [[ ! -f "$TASK_FILE" ]]; then
  echo "Task file not found: $TASK_FILE" >&2
  exit 2
fi

case "$SANDBOX" in
  ""|read-only|workspace-write) ;;
  *) echo "Invalid --sandbox value: $SANDBOX" >&2; exit 2 ;;
esac

if ! command -v codex >/dev/null 2>&1; then
  echo "codex CLI not found on PATH" >&2
  exit 127
fi

if ! command -v git >/dev/null 2>&1; then
  echo "git not found on PATH" >&2
  exit 127
fi

REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || true)"
if [[ -z "$REPO_ROOT" ]]; then
  echo "Not inside a Git repository. Run from a repo or use a manual snapshot-based audit." >&2
  exit 2
fi

TASK_FILE="$(cd "$(dirname "$TASK_FILE")" && pwd)/$(basename "$TASK_FILE")"

UTC_TS="$(date -u +%Y%m%dT%H%M%SZ)"
if [[ -z "$OUT_DIR" ]]; then
  OUT_DIR="$REPO_ROOT/.codex/audits/$UTC_TS"
fi
mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"

# Avoid treating this audit directory itself as part of the code under review.
# This matters because the parent often creates task.md under OUT_DIR before invoking the helper.
OUT_DIR_REL=""
case "$OUT_DIR/" in
  "$REPO_ROOT/"*)
    OUT_DIR_REL="${OUT_DIR#$REPO_ROOT/}"
    OUT_DIR_REL="${OUT_DIR_REL%/}"
    ;;
esac

filter_status_out_dir() {
  if [[ -z "$OUT_DIR_REL" ]]; then
    cat
  else
    awk -v p="$OUT_DIR_REL" '
      {
        path = $0
        sub(/^.../, "", path)
        if (path == p || index(path, p "/") == 1) next
        print
      }
    '
  fi
}

filter_path_out_dir() {
  if [[ -z "$OUT_DIR_REL" ]]; then
    cat
  else
    awk -v p="$OUT_DIR_REL" '
      $0 != p && index($0, p "/") != 1 { print }
    '
  fi
}

HAS_HEAD=0
if git -C "$REPO_ROOT" rev-parse --verify HEAD >/dev/null 2>&1; then
  HAS_HEAD=1
fi

# Capture the review surface from the main workspace.
git -C "$REPO_ROOT" status --short --untracked-files=all | filter_status_out_dir > "$OUT_DIR/status.txt"
if [[ "$HAS_HEAD" -eq 1 ]]; then
  git -C "$REPO_ROOT" diff --stat HEAD > "$OUT_DIR/diffstat.txt"
  git -C "$REPO_ROOT" diff --binary HEAD > "$OUT_DIR/change.diff"
else
  {
    echo "No HEAD commit exists in this repository. Diff against HEAD could not be captured."
    echo "The auditor must inspect the current working tree directly."
  } > "$OUT_DIR/diffstat.txt"
  : > "$OUT_DIR/change.diff"
  USE_SCRATCH=0
fi
git -C "$REPO_ROOT" ls-files --others --exclude-standard | filter_path_out_dir > "$OUT_DIR/untracked-files.txt"

SCRATCH_PARENT=""
AUDIT_CWD="$REPO_ROOT"

cleanup() {
  local exit_code=$?
  if [[ "$USE_SCRATCH" -eq 1 && "$KEEP_SCRATCH" -eq 0 && -n "$AUDIT_CWD" && -d "$AUDIT_CWD" ]]; then
    git -C "$REPO_ROOT" worktree remove --force "$AUDIT_CWD" >/dev/null 2>&1 || true
  fi
  if [[ "$USE_SCRATCH" -eq 1 && "$KEEP_SCRATCH" -eq 0 && -n "$SCRATCH_PARENT" && -d "$SCRATCH_PARENT" ]]; then
    rm -rf "$SCRATCH_PARENT" >/dev/null 2>&1 || true
  fi
  exit "$exit_code"
}
trap cleanup EXIT

if [[ "$USE_SCRATCH" -eq 1 ]]; then
  SCRATCH_PARENT="$(mktemp -d "${TMPDIR:-/tmp}/codex-exec-audit.XXXXXX")"
  AUDIT_CWD="$SCRATCH_PARENT/worktree"
  git -C "$REPO_ROOT" worktree add --detach "$AUDIT_CWD" HEAD --quiet

  if [[ -s "$OUT_DIR/change.diff" ]]; then
    git -C "$AUDIT_CWD" apply --whitespace=nowarn "$OUT_DIR/change.diff"
  fi

  if [[ -s "$OUT_DIR/untracked-files.txt" ]]; then
    while IFS= read -r rel_path; do
      [[ -z "$rel_path" ]] && continue
      src="$REPO_ROOT/$rel_path"
      dest="$AUDIT_CWD/$rel_path"
      if [[ -f "$src" || -L "$src" ]]; then
        mkdir -p "$(dirname "$dest")"
        cp -p "$src" "$dest"
      fi
    done < "$OUT_DIR/untracked-files.txt"
  fi

  if [[ -z "$SANDBOX" ]]; then
    SANDBOX="workspace-write"
  fi
else
  if [[ -z "$SANDBOX" ]]; then
    SANDBOX="read-only"
  fi
fi

INPUT_DIR="$AUDIT_CWD/.codex/independent-audit-input"
mkdir -p "$INPUT_DIR/extra-context"
cp "$TASK_FILE" "$INPUT_DIR/task.md"
cp "$OUT_DIR/status.txt" "$INPUT_DIR/status.txt"
cp "$OUT_DIR/diffstat.txt" "$INPUT_DIR/diffstat.txt"
cp "$OUT_DIR/change.diff" "$INPUT_DIR/change.diff"
cp "$OUT_DIR/untracked-files.txt" "$INPUT_DIR/untracked-files.txt"

: > "$INPUT_DIR/test-commands.txt"
if [[ ${#TEST_COMMANDS[@]} -gt 0 ]]; then
  for cmd in "${TEST_COMMANDS[@]}"; do
    printf '%s\n' "$cmd" >> "$INPUT_DIR/test-commands.txt"
  done
fi

: > "$INPUT_DIR/extra-context-manifest.txt"
if [[ ${#EXTRA_CONTEXT_FILES[@]} -gt 0 ]]; then
  idx=0
  for extra in "${EXTRA_CONTEXT_FILES[@]}"; do
    if [[ ! -f "$extra" ]]; then
      echo "Extra context file not found: $extra" >&2
      exit 2
    fi
    extra_abs="$(cd "$(dirname "$extra")" && pwd)/$(basename "$extra")"
    idx=$((idx + 1))
    dest_name="$(printf '%03d-%s' "$idx" "$(basename "$extra_abs")")"
    cp "$extra_abs" "$INPUT_DIR/extra-context/$dest_name"
    printf '%s -> %s\n' "$extra_abs" ".codex/independent-audit-input/extra-context/$dest_name" >> "$INPUT_DIR/extra-context-manifest.txt"
  done
fi

SCHEMA_PATH="$AUDIT_CWD/.codex/independent-audit-report.schema.json"
PROMPT_PATH="$AUDIT_CWD/.codex/independent-audit-prompt.md"
REPORT_PATH="$AUDIT_CWD/.codex/independent-audit-report.json"
STDOUT_LOG="$OUT_DIR/codex-stdout.log"
STDERR_LOG="$OUT_DIR/codex-stderr.log"
EXIT_CODE_FILE="$OUT_DIR/codex-exit-code.txt"

cat > "$SCHEMA_PATH" <<'SCHEMA'
{
  "type": "object",
  "properties": {
    "verdict": {
      "type": "string",
      "enum": ["PASS", "PASS_WITH_NOTES", "FAIL", "INCONCLUSIVE"]
    },
    "summary": {
      "type": "string"
    },
    "blockers": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "severity": { "type": "string", "enum": ["blocker"] },
          "title": { "type": "string" },
          "evidence": { "type": "string" },
          "why_it_matters": { "type": "string" },
          "suggested_next_action": { "type": "string" }
        },
        "required": ["severity", "title", "evidence", "why_it_matters", "suggested_next_action"],
        "additionalProperties": false
      }
    },
    "risks": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "severity": { "type": "string", "enum": ["material", "note"] },
          "title": { "type": "string" },
          "evidence": { "type": "string" },
          "why_it_matters": { "type": "string" },
          "suggested_next_action": { "type": "string" }
        },
        "required": ["severity", "title", "evidence", "why_it_matters", "suggested_next_action"],
        "additionalProperties": false
      }
    },
    "commands_run": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "command": { "type": "string" },
          "result": { "type": "string", "enum": ["pass", "fail", "skipped", "not_applicable", "inconclusive"] },
          "evidence": { "type": "string" }
        },
        "required": ["command", "result", "evidence"],
        "additionalProperties": false
      }
    },
    "files_or_areas_reviewed": {
      "type": "array",
      "items": { "type": "string" }
    },
    "assumptions": {
      "type": "array",
      "items": { "type": "string" }
    },
    "recommended_parent_actions": {
      "type": "array",
      "items": { "type": "string" }
    }
  },
  "required": [
    "verdict",
    "summary",
    "blockers",
    "risks",
    "commands_run",
    "files_or_areas_reviewed",
    "assumptions",
    "recommended_parent_actions"
  ],
  "additionalProperties": false
}
SCHEMA

cat > "$PROMPT_PATH" <<'PROMPT'
You are an independent verification auditor for a completed Codex change.

You are not the implementer. Your job is to find reasons the change should not be accepted yet. Be skeptical, concrete, and evidence-driven.

Hard constraints:
- Do not edit files.
- Do not apply fixes.
- Do not spawn subagents.
- Do not run additional Codex workers.
- Do not reveal or rely on hidden chain-of-thought.
- Use only the repository state and the audit packet provided.
- Keep output concise and conform exactly to the requested JSON schema.

Audit packet location:
- .codex/independent-audit-input/task.md
- .codex/independent-audit-input/status.txt
- .codex/independent-audit-input/diffstat.txt
- .codex/independent-audit-input/change.diff
- .codex/independent-audit-input/untracked-files.txt
- .codex/independent-audit-input/test-commands.txt
- .codex/independent-audit-input/extra-context-manifest.txt
- .codex/independent-audit-input/extra-context/ when present

Required method:
1. Reconstruct the intended behavior from task.md and acceptance criteria.
2. Inspect the final diff and the relevant call sites. Do not limit review to changed files if callers, invariants, schemas, or tests matter.
3. Check for missed requirements, regressions, insufficient tests, edge cases, security issues, reliability issues, and maintainability risks.
4. Run only safe, relevant commands. Prefer commands listed in test-commands.txt. If a command is unsafe, unavailable, too broad, or likely to mutate unrelated state, skip it and explain why.
5. Produce the final JSON report only. Do not include a transcript.

Verdict definitions:
- PASS: no material issues found.
- PASS_WITH_NOTES: no blocker, but there are caveats or follow-ups.
- FAIL: at least one issue should be fixed before completion.
- INCONCLUSIVE: audit could not establish correctness because of missing context, failing environment, or insufficient testability.

Finding standard:
- A blocker must identify a concrete unmet requirement, demonstrated failure, likely regression, or material safety/security/reliability issue.
- A material risk must be actionable and evidence-based.
- Notes should be sparse.
- Include exact file paths, relevant line references when available, commands run, and observed outcomes.
PROMPT

cp "$PROMPT_PATH" "$OUT_DIR/audit-prompt.md"
cp "$SCHEMA_PATH" "$OUT_DIR/audit-report.schema.json"

{
  echo "timestamp_utc=$UTC_TS"
  echo "repo_root=$REPO_ROOT"
  echo "out_dir=$OUT_DIR"
  echo "audit_cwd=$AUDIT_CWD"
  echo "use_scratch=$USE_SCRATCH"
  echo "keep_scratch=$KEEP_SCRATCH"
  echo "sandbox=$SANDBOX"
  echo "model=${MODEL:-<default>}"
  echo "task_file=$TASK_FILE"
  if [[ ${#TEST_COMMANDS[@]} -gt 0 ]]; then
    echo "test_commands:"
    for cmd in "${TEST_COMMANDS[@]}"; do
      echo "- $cmd"
    done
  else
    echo "test_commands=<none supplied>"
  fi
} > "$OUT_DIR/metadata.txt"

CODEX_CMD=(codex exec --cd "$AUDIT_CWD" --sandbox "$SANDBOX" --output-schema "$SCHEMA_PATH" --output-last-message "$REPORT_PATH")
if [[ -n "$MODEL" ]]; then
  CODEX_CMD+=(--model "$MODEL")
fi
CODEX_CMD+=(-)

{
  printf 'Command:'
  for part in "${CODEX_CMD[@]}"; do
    printf ' %q' "$part"
  done
  printf '\n'
} > "$OUT_DIR/codex-command.txt"

set +e
"${CODEX_CMD[@]}" < "$PROMPT_PATH" > "$STDOUT_LOG" 2> "$STDERR_LOG"
CODEX_EXIT=$?
set -e
printf '%s\n' "$CODEX_EXIT" > "$EXIT_CODE_FILE"

if [[ -f "$REPORT_PATH" ]]; then
  cp "$REPORT_PATH" "$OUT_DIR/audit-report.json"
fi

# Keep a compact failure hint without forcing the parent to ingest the full transcript.
if [[ "$CODEX_EXIT" -ne 0 ]]; then
  {
    echo "codex exec exited with status $CODEX_EXIT"
    echo
    echo "Last 80 stderr lines:"
    tail -n 80 "$STDERR_LOG" 2>/dev/null || true
  } > "$OUT_DIR/failure-summary.txt"
  echo "Independent audit failed or was inconclusive. See $OUT_DIR/failure-summary.txt" >&2
  exit "$CODEX_EXIT"
fi

if [[ ! -f "$OUT_DIR/audit-report.json" ]]; then
  echo "codex exec exited 0 but did not produce audit-report.json" >&2
  printf '%s\n' "1" > "$EXIT_CODE_FILE"
  exit 1
fi

# Record whether the auditor dirtied the audit worktree. This is informational; scratch mode protects the parent checkout.
git -C "$AUDIT_CWD" status --short > "$OUT_DIR/auditor-post-status.txt" 2>/dev/null || true

echo "Independent audit completed successfully."
echo "Report: $OUT_DIR/audit-report.json"
echo "Exit code: $OUT_DIR/codex-exit-code.txt"
echo "stdout log: $OUT_DIR/codex-stdout.log"
echo "stderr log: $OUT_DIR/codex-stderr.log"
