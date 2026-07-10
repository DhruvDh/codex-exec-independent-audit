# Version 2 implementation record

Date: 2026-07-10
Candidate version: 2.0.0
Base commit: `524543845a52da7f8008eb50e6c1b91aff7855f4`

## Candidate implemented

The candidate replaces the root-level `codex-exec-independent-audit` package with the directly installable `codex-independent-critique/` skill directory. It removes the runtime Bash wrapper and duplicated verdict rubric; adds explicit-only UI policy, an intention-led method reference, a fillable request, and a versioned structured-report schema; and moves deterministic contract checks outside the shipped package.

The live installed CLI changed one work-order assumption. Codex CLI 0.144.1 rejects `agents.max_depth=0` because the minimum is 1. The released candidate therefore uses the supported command-line `--disable multi_agent` override, verified by `codex --disable multi_agent features list` reporting `multi_agent stable false`, plus `agents.max_threads=1` and a governing no-delegation prompt. This removes the native subagent surface rather than merely limiting recursion.

## Parent validation

- The old helper passed `bash -n` before deletion.
- `python3 -m unittest discover -s tests -v`: 19 tests passed.
- The stream fixture quarantined more than 200 KB each of fake stdout and stderr, preserved a selectable nonzero exit, produced a report-only final artifact, kept bounded failure diagnosis silent, and created distinct concurrent run directories.
- Disposable repositories exercised uncommitted tracked/untracked changes, resolved branch diffs, one commit, a commit range, an artifact set, deliberate mismatch, and mutation during review.
- The official skill `quick_validate.py` passed in an isolated temporary environment containing its validation-only dependencies.
- The report schema passed Draft 2020-12 metaschema validation and validated the sample report.
- `agents/openai.yaml` parsed as YAML and set `allow_implicit_invocation` to false.
- Python compilation and `git diff --check` passed.

## Live operational findings before model work

Two quarantined pre-model attempts exposed compatibility defects and produced no semantic report or model usage:

1. `agents.max_depth=0` exited 1 because CLI 0.144.1 requires a value of at least 1. Disposition: **addressed** by disabling the stable `multi_agent` feature at command-line precedence and adding a regression assertion.
2. The API structured-output subset rejected a property containing `const` without an explicit `type`, although the schema was valid Draft 2020-12 JSON Schema. Disposition: **addressed** by adding `"type": "string"` to `schema_version` and testing it.

Both failures obeyed the failure contract: the parent read `exit-code.txt` first, did not trust a report, did not print raw stderr, and inspected only bounded diagnostic artifacts.

## Model-backed dogfood critique

The corrected command completed with exit code 0 and a schema-valid report. The event stream remained quarantined and was reduced to the following bounded telemetry:

- Thread ID: `019f4dae-36bf-71f2-82f5-fbfbfcb655da`
- Recommendation: `UNABLE_TO_JUDGE`
- Target verified: false
- Agent-spawn markers: 0
- Input tokens: 204,332
- Cached input tokens: 167,680
- Output tokens: 4,350
- Reasoning-output tokens: 1,717
- Event-log size: 75,773 bytes
- Final-report size: 5,792 bytes
- Parent-visible child bytes: 0
- Model/profile: installed default; no override

The report found that the request recorded a 65-character untracked-manifest value beginning `d2561…`, while independent recomputation produced the correct 64-character SHA-256 value beginning `2561…`. `HEAD`, status hash, tracked-diff hash, and file counts all matched. Because the request made any target mismatch fail closed, the critic appropriately stopped before substantive candidate judgment.

### Disposition

- `TARGET-001 — Untracked-manifest fingerprint does not match`: **accepted**. The commissioning request contained a one-character transcription error. The source candidate did not change in response.
- Strength to preserve — redundant, fail-closed target verification: **accepted**. It detected the malformed identifier instead of reviewing a nearby worktree under a false identity claim.
- Substantive candidate recommendation: **not obtained**. `UNABLE_TO_JUDGE` is not an acceptance result.
- Additional model-backed run: **not commissioned**. Version 2 authorized one critic and the completed run consumed that budget. A second run requires explicit owner authorization acknowledging the additional usage.

The post-critique implementation record itself was declared outside the frozen dogfood target. No package behavior changed after the model-backed run.

## Post-dogfood direct self-review

Because the model-backed run stopped at target verification, the implementer performed a direct review of the current worktree against the work order without relying on a transcribed fingerprint. That review initially recommended `REVISE` for three material reasons:

1. the setup could proceed with a nonempty but uncompleted request and made the expensive critic the first checker of manually transcribed target values;
2. the stream-contract test executed a separately maintained copy of the invocation rather than the documented command;
3. qualitative and no-subagent fixture tests established presence, not model behavior.

The candidate was revised as follows:

- The setup now stops before request completion. Target-specific commands write deterministic identity records twice; `cmp` must confirm them byte-for-byte; the editable draft must pass a placeholder gate; and the verified identity is appended verbatim to the final request. No digest or commit ID needs manual transcription.
- Stream tests extract and execute the fenced setup, gate, and invocation blocks from `SKILL.md` itself. The fake CLI proves high-volume quarantine, exit-code truth, silent failure diagnosis, concurrent run uniqueness, and that unfinished requests or mismatched identity records stop before `codex exec`.
- A non-model installed-CLI test verifies that the command-line override reports `multi_agent stable false`. Qualitative fixtures remain intentionally human-judged; their tests now claim contract completeness only, not model correctness. Direct review found that the seven fixtures cover the work order's blocker, clean outcome, omitted dimension, flawed intention, preserved strength, non-code grounds, and unavailable-environment cases.
- Repository-level licensing was restored and development prerequisites were made explicit.

A subsequent direct review found no remaining material defect in the package or its deterministic validation. This is a self-review conclusion, not a claim of independent acceptance; the earlier `UNABLE_TO_JUDGE` report remains part of the record.

## Final reflection

This implementation taught us that independent criticism can be context-contained without a runtime wrapper: direct shell redirection, an exit-code gate, a bounded schema, and a disabled delegation feature kept every child byte out of the author's channel while still preserving durable telemetry. No subagent was started, and the author retained disposition.

It also showed that independence depends on commissioning accuracy. A fail-closed exact-target contract prevented a critic from silently judging the wrong candidate, but a single manually transcribed hash consumed the only model-backed run before substantive criticism began. The instruction-only design was sufficient for stream and authority containment; target preparation was the fragile step. One incident is not enough to justify adding a launcher in version 2, but it is now an observed failure mode to watch rather than a hypothetical one.
