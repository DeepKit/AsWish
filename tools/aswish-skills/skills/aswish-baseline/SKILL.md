---
name: aswish-baseline
description: Review a pending AsWish ChangeSet, record explicit human Decision, verify the frozen Baseline, and export a read-only Handoff with Testing Seams.
disable-model-invocation: true
---

# AsWish Baseline & Handoff

Cross the **Commitment Boundary** only on explicit human authority, freeze an immutable Baseline, and produce a scoped, read-only Handoff for implementation.

Follow `aswish-protocol-discipline` throughout.

## Process

### 1. Present the Candidate ChangeSet

Run:
```text
AsWish.CLI.exe changeset review <project-dir> [changeset-id]
```
Show the human:
- Target node and projection,
- Every Before -> After item grouped by source (`explicit` / `inferred` / `unknown`),
- Cross-projection impact across `function` / `module` / `view` / `data` (and `NotDoing` boundaries).

### 2. Ask for Explicit Human Decision

Present the three formal options and WAIT for the user's explicit choice and rationale:
- **Accept** — commit to Canonical Spec and freeze a new immutable Baseline
- **Reject** — record rejection, leave Canonical Spec untouched
- **Clarify** — record clarification note and return to exploration

NEVER execute `accept` without an explicit human "accept" in this session.

Execute the chosen command:
```text
AsWish.CLI.exe changeset accept <project-dir> <changeset-id> "<rationale>"
# or reject / clarify
```

If rejected or clarified, summarize the recorded Decision ID and stop.

### 3. Verify Canonical Spec & Baseline Integrity

After acceptance, verify both spec invariants and baseline hashes:
```text
AsWish.CLI.exe validate <project-dir>
AsWish.CLI.exe baseline list <project-dir>
AsWish.CLI.exe baseline verify <project-dir> <baseline-id>
```
If `validate` or `baseline verify` fails, stop and surface the exact error; do not proceed to handoff.

### 4. Export Read-Only Handoff + Align Testing Seams

Run:
```text
AsWish.CLI.exe handoff <project-dir> <baseline-id>
```
Before handing off to implementation, confirm two high-leverage execution details with the user (in chat, without mutating Canonical Spec):
1. **Testing Seams:** Identify the highest-level existing seam(s) to verify the change (prefer existing seams; ideally one seam).
2. **Vertical Slice & NotDoing:** Confirm the minimal tracer-bullet change scope and untouched boundary.

Report the frozen `<baseline-id>` and generated handoff path. Remind the user to run `/aswish-diff` after implementation is complete.
