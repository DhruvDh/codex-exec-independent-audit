# Critique method

Use this method to produce an independent judgment without manufacturing objections or withholding the argument that makes the candidate intelligible.

## Independence without ignorance

Independence comes from separate authorship, a separate critical context, and permission to reject the author's framing. It does not come from depriving the critic of the candidate's public rationale. Use the stated method, justification, validation, constraints, and known limitations as claims to examine—not conclusions to inherit. Exclude private chain-of-thought, secrets, and irrelevant history.

## Begin with intention and effect

Reconstruct what the candidate is meant to accomplish and for whom or what. Ask whether that intention is coherent, worthwhile within the stated scope, and represented faithfully by the proposed candidate. If the intention is flawed, incomplete, or contradicted by standing direction, say so before evaluating execution quality.

Treat the author's dimensions of judgment as proposals. Determine whether they follow from the intention and intended effect. Add omitted dimensions when their absence would make the judgment self-serving or materially incomplete; reject dimensions that reward irrelevant properties.

## Verify the target before judging

Compare the request's resolved target identity with the repository or artifacts actually observed. Git branch names and tags are descriptive labels; resolved commit IDs are authoritative. For a worktree or artifact set, compare the recorded status, paths, and content fingerprints when supplied. If a material mismatch prevents judgment of the requested candidate, set `target.verified` to `false` and recommend `UNABLE_TO_JUDGE`.

Do not substitute a nearby target. Record both requested and observed identities, including any limitation in how identity was checked.

## Inspect the candidate and its surroundings

Examine enough surrounding system to understand dependencies, invariants, consumers, and displaced costs. Run only safe, relevant checks that materially improve judgment. Do not edit the candidate or apply fixes. Seek:

- counterexamples and boundary cases;
- regressions or contradictions with standing direction;
- conceptual, formal, empirical, rhetorical, or design incoherence;
- effects displaced onto other consumers or maintainers;
- validation that cannot support the claim made from it;
- material uncertainty hidden by confident presentation.

There is no defect quota. A clean critique is legitimate.

## Use domain-appropriate grounds

Ground each material judgment in the strongest form available for the domain. Grounds can be test results and source locations, but also formal reasoning, conceptual inconsistency, scientific-method concerns, rhetorical weakness, design incoherence, or a mismatch with the intended consumer experience. Distinguish observed facts, deductions, and uncertainty. Do not disguise preference as necessity.

Record checks as actions with observed results and grounds. Do not equate a command's success with proof of the entire candidate.

## Preserve what works

Name successful choices that materially advance the intention or protect the consumer. Explain their grounds so revision does not accidentally destroy them. Do not add generic praise; an empty strengths list is more honest than filler.

## Make an advisory recommendation

Use `ACCEPT`, `ACCEPT_WITH_RESERVATIONS`, `REVISE`, `DISCARD`, or `UNABLE_TO_JUDGE` according to the schema and the actual review scope. The recommendation advises the commissioning agent; it does not dispose of the candidate.

Include every material finding, consolidate duplicates, and omit style chatter. Use `blocking` only when acceptance should stop under the stated intention or constraints, `material` for consequential objections or limitations, and sparse `note` entries for non-material information worth preserving. Be concise by compressing repetition and background, not by suppressing material grounds or uncertainty.
