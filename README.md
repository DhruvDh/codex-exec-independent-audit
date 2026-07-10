# Codex Independent Critique

Version 2.0.0 is an explicit Codex skill for commissioning one independent criticism of a completed candidate. The critic receives the candidate's public argument and exact target, works read-only in a separate `codex exec` process, and returns a concise advisory JSON report. Its stdout, stderr, and execution telemetry remain quarantined in local files.

The shipped skill is [`codex-independent-critique/`](codex-independent-critique/). It contains instructions, a request template, a report schema, and the critical method—no runtime wrapper or dependency.

## Install

Copy or symlink `codex-independent-critique/` into a Codex skills directory. Invoke it explicitly as `$codex-independent-critique`; implicit invocation is disabled because every use starts another model run.

## Version 1 migration

Version 2 replaces `codex-exec-independent-audit` without a compatibility alias.

1. Remove the old `codex-exec-independent-audit` skill directory.
2. Install `codex-independent-critique/` under that exact directory name.
3. Replace explicit `$codex-exec-independent-audit` references with `$codex-independent-critique`.
4. Stop calling `scripts/run-independent-audit.sh`; version 2 uses the documented `codex exec` invocation directly.

Existing local audit artifacts can remain archived, but they are not inputs to the new skill unless a review request explicitly names them.

## Development

The source-level suite requires Python 3, Git, Ruby's standard YAML parser, and standard Unix shell tools. When the Codex CLI is installed, it also verifies that the command-line feature override reports `multi_agent` as disabled.

Run it with:

```bash
python3 -m unittest discover -s tests -v
```

The suite executes the fenced setup, validation, and invocation blocks extracted from `SKILL.md`; validates package policy and schema shape; exercises stream quarantine with a fake `codex`; checks target-identity behavior in disposable repositories; and verifies the completeness of qualitative method fixtures without claiming to score model judgment. Live dogfood evidence and the implementer's disposition are recorded in [`docs/version-2-implementation.md`](docs/version-2-implementation.md).
