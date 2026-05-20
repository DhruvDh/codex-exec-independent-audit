# Independent Audit Verdict Rubric

Use this rubric when interpreting the auditor's report.

## PASS

No material issue was found. The auditor inspected the diff, relevant call sites, and either ran meaningful checks or explained why static review was sufficient.

A PASS does not mean exhaustive proof of correctness. It means no acceptance-blocking defect was found under the stated audit scope.

## PASS_WITH_NOTES

No acceptance blocker was found, but there are caveats the parent should understand. Examples:

- Coverage is thin but the change is plausibly correct.
- A non-critical edge case remains.
- The code works but the design has maintainability debt.
- The auditor could not run one optional check, but other evidence was adequate.

## FAIL

At least one issue should be fixed before the parent claims completion. Examples:

- A requirement or acceptance criterion is unmet.
- A regression is likely or demonstrated.
- A test, typecheck, lint, or build command fails because of the change.
- A security, data loss, authorization, concurrency, or persistence risk is material.
- The implementation changes behavior beyond the task in a harmful way.

## INCONCLUSIVE

The auditor could not establish correctness. Examples:

- Required dependencies or services are unavailable.
- The task specification is too ambiguous.
- The diff is missing relevant files.
- The repository cannot be built or tested enough to judge the change.

For INCONCLUSIVE, the parent should not report full verification. It should state the limitation and the smallest next step needed to resolve it.
