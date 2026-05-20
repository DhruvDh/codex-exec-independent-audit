---
name: codex-exec-independent-audit
description: Final-leg independent audit for completed plan-execute-verify workflows after an implementation or final diff exists. Use when the user asks for an independent final audit, adversarial final check, second opinion on a completed change, or Codex exec auditor. Delegates only final verification to a separate non-interactive `codex exec` auditor; captures stdout/stderr without polluting the parent context; waits for the child process exit code before proceeding. Do not use for ordinary code review, initial planning, implementation, or native subagent fan-out.
---

# Codex Exec Independent Audit

## Purpose

Use this skill when the main Codex session has already planned and executed a change, and the final leg should be checked by an independent non-interactive Codex process. The goal is not to create a multi-agent implementation workflow. The goal is to add a skeptical, isolated verification pass before the parent session reports success.

The parent session remains responsible for the result. The `codex exec` auditor supplies independent evidence, objections, and a verdict; it does not become the owner of the task.

## When to use this skill

Use this skill when any of these are true:

- The user explicitly asks for an independent final audit, adversarial final check, second opinion on a completed implementation, or `codex exec` auditor after changes are done.
- The task followed a plan-execute-verify pattern and the implementation now has a concrete final diff.
- The completed change is non-trivial and touches correctness, tests, data migrations, auth, security, concurrency, payment, persistence, or public API behavior.
- The parent session has a final diff and wants an isolated final verification pass before claiming completion.

Do not use this skill for ordinary code review, initial planning, implementation, broad exploration, or parallel task decomposition. Do not invoke native Codex subagents as a substitute for this workflow. By default, run one independent `codex exec` auditor only.

## Non-negotiable audit rules

1. **Final-leg only.** Finish the main implementation and local sanity checks first. Then run the independent audit.
2. **Independence.** Give the auditor the user-visible task, acceptance criteria, final repository state, diff, relevant files, and test commands/results. Do not pass private reasoning, implementation rationales, self-justifying summaries, or leading claims such as “this is probably correct.”
3. **No mutation of the main workspace.** The auditor must not edit source files or apply fixes. If tests or build tools need write access, run the auditor in a disposable worktree or snapshot with `--sandbox workspace-write`; otherwise prefer `--sandbox read-only`.
4. **Skeptical mandate.** Prompt the auditor to look for blockers, missed requirements, regressions, edge cases, insufficient tests, incorrect assumptions, and security or reliability risks.
5. **Evidence over opinion.** Require file paths, commands run, observed outputs, and reasoning tied to the diff. Vague confidence is not an audit finding.
6. **Parent reconciliation.** After the audit, the parent session must inspect the report, verify any claimed blocker before acting on it when feasible, and either fix issues or explain why they are non-blocking.
7. **No recursive delegation.** The auditor must not spawn more agents or run additional `codex exec` workers unless the user explicitly requested multiple independent audits.
8. **Stream discipline.** Treat `stdout`, `stderr`, and the final report file as separate artifacts. Do not paste raw child-process transcripts into the parent context unless debugging requires it.
9. **Exit-code gate.** The parent must wait for `codex exec` to exit and must check the exit code before reading or trusting the report. A non-zero exit is an audit failure or inconclusive audit, not a pass.
10. **Context hygiene.** The parent should read only the final structured report and, when necessary, the small stderr tail or command log. Leave full logs on disk.

## Preferred workflow

### 1. Complete the parent implementation first

Before invoking the auditor, the parent session should know:

- The user’s original request and acceptance criteria.
- The files changed and intended behavior change.
- The test, lint, typecheck, or build commands already run by the parent session.
- Any known failures, skipped checks, environmental limitations, or unresolved uncertainty.

If there is no concrete implementation or final diff yet, do not run the audit. Continue the main task first.

### 2. Create an audit packet

Create an audit directory such as `.codex/audits/<UTC_TIMESTAMP>/`. Do not commit this directory unless the user asks for audit artifacts to be checked in.

The audit packet should include:

- `task.md`: the user-visible task, acceptance criteria, and any explicit constraints.
- `parent-checks.md`: commands the parent ran and the outcome, including failures or skipped checks.
- `status.txt`: `git status --short`.
- `diffstat.txt`: `git diff --stat HEAD`.
- `change.diff`: `git diff --binary HEAD`.
- `untracked-files.txt`: `git ls-files --others --exclude-standard`.

Do not include hidden chain-of-thought or internal scratchpad reasoning. The auditor needs the problem statement and the artifact under review, not the parent’s private deliberation.

### 3. Run the independent `codex exec` auditor

If this skill directory contains `scripts/run-independent-audit.sh`, prefer the helper script because it snapshots tracked and untracked changes, creates a disposable audit worktree by default, asks for structured output, captures streams separately, and writes review artifacts. Resolve the script path relative to this `SKILL.md` file.

Example invocation:

```bash
SKILL_DIR="$HOME/.agents/skills/codex-exec-independent-audit"
AUDIT_DIR=".codex/audits/$(date -u +%Y%m%dT%H%M%SZ)"
mkdir -p "$AUDIT_DIR"

cat > "$AUDIT_DIR/task.md" <<'TASK'
User request:
<copy the user-visible request here>

Acceptance criteria:
- <criterion 1>
- <criterion 2>

Parent checks already run:
- <command>: <pass/fail/skipped and short evidence>

Known limitations or uncertainties:
- <none, or list them explicitly>
TASK

"$SKILL_DIR/scripts/run-independent-audit.sh" \
  --task-file "$AUDIT_DIR/task.md" \
  --out-dir "$AUDIT_DIR" \
  --test-command "<primary test/lint/typecheck command>"
```

Use repeated `--test-command` flags for multiple recommended commands. Omit `--test-command` when no safe command is known; the auditor may still perform static review.

The helper writes, at minimum:

- `audit-report.json`: the only child output the parent should normally read.
- `codex-exit-code.txt`: the exit code gate.
- `codex-stdout.log`: child stdout, which may include the final response or JSONL events depending on flags.
- `codex-stderr.log`: child stderr, which may include progress, warnings, and command status.
- `audit-prompt.md`: the exact prompt sent to the child auditor.
- `audit-report.schema.json`: the structured report schema.
- `metadata.txt`: command, sandbox, repo, scratch-worktree, and timestamp details.

The parent must not stream `codex-stdout.log` or `codex-stderr.log` into its own reasoning context. The parent should first read `codex-exit-code.txt`. If the exit code is `0`, read `audit-report.json`. If the exit code is non-zero, inspect only a short stderr tail and treat the audit as failed or inconclusive.

### 4. Manual fallback with strict stream handling

If the helper script is unavailable, use this pattern. It blocks until `codex exec` exits, records the exit code, and avoids dumping the child transcript into the parent session.

```bash
REPO_ROOT="$(git rev-parse --show-toplevel)"
AUDIT_DIR="$REPO_ROOT/.codex/audits/$(date -u +%Y%m%dT%H%M%SZ)"
mkdir -p "$AUDIT_DIR"

git -C "$REPO_ROOT" status --short > "$AUDIT_DIR/status.txt"
git -C "$REPO_ROOT" diff --stat HEAD > "$AUDIT_DIR/diffstat.txt"
git -C "$REPO_ROOT" diff --binary HEAD > "$AUDIT_DIR/change.diff"
git -C "$REPO_ROOT" ls-files --others --exclude-standard > "$AUDIT_DIR/untracked-files.txt"

cat > "$AUDIT_DIR/audit-prompt.md" <<'PROMPT'
You are an independent verification auditor for a completed Codex change.

Your job is to find correctness, requirement, regression, test, security, reliability, and maintainability problems in the final repository state. You did not implement the change. Do not edit files. Do not apply fixes. Do not spawn subagents or other Codex workers.

Audit inputs:
- Read the task, parent checks, status, diffstat, final diff, and untracked-file list in the audit directory.
- Inspect the repository state and relevant call sites, not only changed files.

Required method:
1. Reconstruct the intended behavior from the task and acceptance criteria.
2. Inspect the diff and the relevant call sites.
3. Run only safe, relevant commands. Prefer the test commands named in the audit packet.
4. Look for missed requirements, regressions, edge cases, insufficient tests, and security/reliability risks.
5. Return a concise report with: verdict, blockers, non-blocking risks, commands run, evidence, and recommended next actions.

Verdict definitions:
- PASS: no material issues found.
- PASS_WITH_NOTES: no blocker, but there are caveats or follow-ups.
- FAIL: at least one issue should be fixed before completion.
- INCONCLUSIVE: audit could not establish correctness because of missing context, failing environment, or insufficient testability.
PROMPT

set +e
codex exec \
  --cd "$REPO_ROOT" \
  --sandbox read-only \
  --output-last-message "$AUDIT_DIR/audit-report.md" \
  - < "$AUDIT_DIR/audit-prompt.md" \
  > "$AUDIT_DIR/codex-stdout.log" \
  2> "$AUDIT_DIR/codex-stderr.log"
CODEX_EXIT=$?
set -e
printf '%s\n' "$CODEX_EXIT" > "$AUDIT_DIR/codex-exit-code.txt"

if [ "$CODEX_EXIT" -ne 0 ]; then
  echo "Independent audit did not complete successfully. Inspect a short stderr tail only:" >&2
  tail -n 80 "$AUDIT_DIR/codex-stderr.log" >&2
  exit "$CODEX_EXIT"
fi
```

Use the manual fallback with `--sandbox workspace-write` only in an isolated disposable worktree or snapshot, not in the main workspace, when test/build commands need to write files.

### 5. Reconcile the audit report

Read the audit report only after confirming that `codex exec` exited successfully.

- If the process exit code is non-zero, treat the audit as failed or inconclusive. Do not claim an independent pass.
- If the verdict is `FAIL`, treat each blocker as a candidate defect. Verify it when feasible, fix confirmed blockers, then rerun appropriate parent checks and consider rerunning the independent audit.
- If the verdict is `PASS_WITH_NOTES`, distinguish true residual risk from harmless observations. Mention material caveats in the final response.
- If the verdict is `INCONCLUSIVE`, do not claim full verification. State what could and could not be verified and why.
- If the verdict is `PASS`, still report the checks actually performed. Do not overstate coverage.

The parent final answer should include:

- What was changed.
- What parent-side checks were run.
- That an independent `codex exec` audit was run.
- The audit exit status and verdict.
- Any blockers fixed after the audit, or any remaining caveats.

## Auditor prompt standard

When writing the auditor prompt, use neutral language. Avoid claims like “the implementation should now be correct.” Prefer:

> Audit this final repository state against the task and acceptance criteria. Try to find reasons this should not be accepted yet.

The auditor must be instructed to produce findings that are actionable. A useful finding has:

- A severity: blocker, material risk, or note.
- A concrete location or command-output citation.
- An explanation of why the behavior violates the task, breaks an invariant, or creates risk.
- A minimal suggested next action.

## Context hygiene standard

The audit is meant to reduce parent-context contamination, not amplify it.

The parent should normally consume only this small summary surface:

1. `codex-exit-code.txt`.
2. `audit-report.json` or `audit-report.md`.
3. At most the last 40 to 80 lines of `codex-stderr.log` if the child failed.
4. Specific evidence files only when the report cites something that must be verified.

The parent should not ingest full JSONL event streams, complete stdout transcripts, verbose test output, or the auditor’s intermediate reasoning. If the child emits large output, keep it in artifact files and summarize only the verified result.

## Safety and artifact discipline

- Do not pass secrets, tokens, private credentials, or unrelated user data into the audit packet.
- Keep audit prompts and reports out of commits unless the user explicitly asks to preserve them in the repository.
- Prefer a scratch worktree for tests that create build artifacts, caches, snapshots, or generated files.
- Never use `--dangerously-bypass-approvals-and-sandbox` or equivalent full-bypass settings for this skill unless the user explicitly requests it and the environment is intentionally isolated. The helper only accepts `read-only` and `workspace-write` sandbox policies.
- If the repository has no Git history or the diff cannot be captured, use a manual snapshot-based audit and state the limitation.
