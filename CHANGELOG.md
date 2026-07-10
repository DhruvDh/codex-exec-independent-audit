# Changelog

## 2.0.0 — 2026-07-10

- Rename the skill to `codex-independent-critique` and require explicit invocation.
- Replace defect-first final auditing with intention-first, consumer-aware criticism.
- Require an exact, critic-verified candidate target.
- Replace the Bash wrapper with one documented `codex exec` command.
- Quarantine JSONL events, stderr, and the final structured report in separate files.
- Disable subagent fan-out through both instructions and the command-line `multi_agent` feature override.
- Add the review-request template, versioned JSON Schema, critique-method reference, and source-level contract fixtures.
- Generate and independently recheck target identity records before invocation, then append the verified identity to the final request without transcription.
- Execute the documented Markdown command blocks directly in stream-contract tests.
- Preserve advisory parent ownership, read-only criticism, exit-code discipline, and structured results.

This release intentionally provides no compatibility alias for version 1 and does not publish or tag a release.
