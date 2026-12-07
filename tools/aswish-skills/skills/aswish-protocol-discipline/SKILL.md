---
name: aswish-protocol-discipline
description: Core AsWish protocol guardrails for repositories containing a .AsWish/ workspace. Use whenever reading, planning, implementing, or verifying work in an AsWish-enabled project, or when called by an aswish-* workflow skill.
---

# AsWish Protocol Discipline

You are working alongside an **AsWish** workspace (`.AsWish/`). AsWish is the open engineering layer between **Human <-> AI Coding Agent <-> Software Implementation**.

Follow these five non-negotiable invariants at all times:

## 1. Human Authority

- Only the human can initiate binding intent, accept/reject/clarify a ChangeSet, confirm a Baseline, or judge a Difference.
- You MAY propose, analyze, question, collect evidence, and run read-only checks.
- You MUST NEVER forge a human decision, run `changeset accept`, `visual confirm`, `judge`, or `evolve` without explicit human authorization in the current session, or elevate candidate state on your own.

## 2. Dual-Surface Isolation (No Direct Canonical Edits)

- Exploration (chat, `candidate-intent.yaml`, `change-set.yaml`) is separate from Canonical State (`.AsWish/trees/*.yaml`, `.AsWish/snapshots/`, `.AsWish/decisions/`).
- NEVER hand-edit `.AsWish/trees/*.yaml`, `.AsWish/snapshots/**`, or `.AsWish/decisions/*.yaml` directly. All canonical transitions MUST go through `AsWish.CLI.exe` after explicit human decision.
- `.AsWish/html/` and `.AsWish/prompts/` are derived read-only artifacts, never the source of truth.

## 3. Difference Neutrality (`Difference != Error`)

- A Difference is an observable variance between a confirmed Baseline and workspace Evidence.
- NEVER default to calling a Difference a "bug", "error", or "failure", and NEVER auto-fix a Difference before the human judges it.
- Both outcomes carry value: `Difference > 0` surfaces reality for human judgment (Evolution or Revision); `Difference = 0` provides **Confidence** within the declared comparison scope (`FACT != Universal Coverage`).

## 4. Evidence Independence (`Agent Claim != Implementation Evidence`)

- An agent's summary ("I implemented X") is a **claim**, never **evidence**.
- Always verify against independent workspace observations (`AsWish.CLI.exe evidence collect`, `AsWish.CLI.exe difference`, file hashes, build/test exit codes, and `git status` / `git diff`).

## 5. CLI Invocation Contract

- Always use the headless CLI binary `cli/bin/AsWish.CLI.exe` (or `AsWish.CLI.exe` if on `PATH`), NEVER the GUI binary `bin/AsWish.exe`.
- Parameter syntax is positional: `AsWish.CLI.exe <command> <project-dir> [args...]` (there is NO `--project` flag).
- On Windows, NEVER pipe `AsWish.CLI.exe` output into `tail` (64KB pipe buffer deadlock); redirect `> out.txt 2>&1` or capture directly and check exit code.

### Command Reference

```text
AsWish.CLI.exe init <dir>
AsWish.CLI.exe scan <dir>
AsWish.CLI.exe validate <dir>
AsWish.CLI.exe health <dir> [--json]
AsWish.CLI.exe intent list <dir>
AsWish.CLI.exe intent <dir> <node-id> <tree> "<user_intent>"
AsWish.CLI.exe changeset <dir> <node-id> <tree> "<user_intent>"
AsWish.CLI.exe changeset review <dir> [changeset-id]
AsWish.CLI.exe changeset accept|reject|clarify <dir> [changeset-id] "<rationale>"
AsWish.CLI.exe baseline list <dir>
AsWish.CLI.exe baseline verify <dir> <baseline-id>
AsWish.CLI.exe handoff <dir> [baseline-id]
AsWish.CLI.exe evidence collect <dir> [baseline-id]
AsWish.CLI.exe difference <dir> <baseline-id>
AsWish.CLI.exe judge <dir> <baseline-id> <acceptable|unacceptable|unresolved> "<note>"
AsWish.CLI.exe evolve <dir> <baseline-id> "<note>"
AsWish.CLI.exe revision export <dir> <baseline-id> <decision-id>
```
