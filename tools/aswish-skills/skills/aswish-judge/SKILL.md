---
name: aswish-judge
description: Guide explicit human judgment on AsWish Differences and execute either Evolution (new Baseline) or Revision (re-enter intent loop).
disable-model-invocation: true
---

# AsWish Judge (Evolution / Revision)

Turn observable Differences into an explicit, traceable **Human Judgment** without erasing history or automating authority.

Follow `aswish-protocol-discipline` throughout.

## Process

### 1. Load Observable Differences

Read `.AsWish/difference.yaml` (and `.AsWish/evidence/implementation-evidence.yaml` if needed).
If `difference.yaml` does not exist or is stale relative to recent code changes, tell the user to run `/aswish-diff` first and stop.

Present a concise, neutral summary of each Difference (`node_id`, `kind`, `changed_aspect`, `baseline_hash` vs `evidence_hash`, `note`).

### 2. Ask the Human to Judge

Explain the three formal outcomes and WAIT for the user's explicit judgment + rationale:
- **`acceptable` (Evolution)** — The divergence is intentional or better than the prior baseline; keep reality and optionally evolve to a new Baseline.
- **`unacceptable` (Revision)** — The divergence violates intent; record rejection and export a Revision package to re-enter the loop.
- **`unresolved`** — Keep open until more evidence or discussion is available.

NEVER decide or auto-fix on the human's behalf.

### 3. Record Judgment & Execute Chosen Exit

1. Record the formal judgment:
   ```text
   AsWish.CLI.exe judge <project-dir> <baseline-id> <acceptable|unacceptable|unresolved> "<note>"
   ```
2. Follow the branch chosen by the human:
   - **Evolution (`acceptable`)**: Ask whether to freeze the evolved Baseline now. If confirmed:
     ```text
     AsWish.CLI.exe evolve <project-dir> <baseline-id> "<note>"
     AsWish.CLI.exe baseline list <project-dir>
     AsWish.CLI.exe baseline verify <project-dir> <new-baseline-id>
     ```
     Confirm `ParentBaseline` lineage is preserved.
   - **Revision (`unacceptable`)**: Capture the recorded `<decision-id>` and export the revision handoff:
     ```text
     AsWish.CLI.exe revision export <project-dir> <baseline-id> <decision-id>
     ```
     Direct the user back to `/aswish-manifest` (if intent needs reframing) or to targeted implementation followed by `/aswish-diff`.
   - **Unresolved**: Confirm the open decision is recorded and stop cleanly.

### 4. Optional Mechanical Learning Check

Before closing, briefly ask one question:
> Did this round reveal a repeatable mechanical mismatch that belongs in an automated check (validator, schema, linter, or unit test) rather than another prose instruction?

If yes, note it as a concrete candidate follow-up; do not silently broaden the current task.
