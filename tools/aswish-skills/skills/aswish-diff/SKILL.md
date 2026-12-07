---
name: aswish-diff
description: Collect independent workspace Implementation Evidence and compute neutral Differences against a confirmed AsWish Baseline.
disable-model-invocation: true
---

# AsWish Diff (Evidence & Difference Visibility)

Answer **"Are we still building the same thing? Where did the difference enter?"** using independent workspace facts — never the coding agent's self-report.

Follow `aswish-protocol-discipline` throughout.

## Process

### 1. Select the Confirmed Baseline

If the user did not supply a `<baseline-id>`, list available baselines and pick the active target (ask if ambiguous):
```text
AsWish.CLI.exe baseline list <project-dir>
```

### 2. Collect Independent Implementation Evidence

Run:
```text
AsWish.CLI.exe evidence collect <project-dir> <baseline-id>
```
Then compute deterministic differences:
```text
AsWish.CLI.exe difference <project-dir> <baseline-id>
```

### 3. Inspect Both Difference Report and Raw Evidence (No Blind Spots)

Read BOTH artifacts directly:
- `.AsWish/difference.yaml`
- `.AsWish/evidence/implementation-evidence.yaml`

Also run a read-only workspace check (`git status --short` and `git diff --stat`) in `<project-dir>`.

Explicitly check and surface:
- Any `Missing`, `Extra`, or `Changed` (`content` / `relation` / `both`) items in `difference.yaml`,
- Any `is_degraded: true` flag and `degraded_reason`,
- Any evidence entries marked `is_stale: true`, missing on disk, unresolved ref, `Graceful fallback: pure spec baseline`, or noting `source_file_hash changed` — **even if `difference.yaml` reports `items: []`** (a source file changed without updating `.AsWish/trees/` is real workspace drift, never report false Confidence).

### 4. Present Neutral Findings

Use neutral, non-judgmental wording (`Difference != Error`):
- **When differences or workspace drift exist:** Group into a concise table (`Node / File`, `Observed Kind`, `Baseline Fact`, `Workspace Evidence`). Do NOT label items as bugs and do NOT edit code. Point the user to `/aswish-judge`.
- **When `items: []`, not degraded, and no unreflected file/hash drift:** Explicitly report **Confidence** — observed workspace state matches `<baseline-id>` within the checked scope (state the scope honestly: `FACT != Universal Coverage`).
