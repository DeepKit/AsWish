# aswish-skills

Minimal, composable agent skills that connect AI coding agents (Claude Code, Codex, Cursor, Gemini CLI, Antigravity) to an **AsWish** `.AsWish/` workspace via `AsWish.CLI.exe`.

AsWish is **not** an agent orchestrator, an IDE, a coding agent, or a bug finder. It is the open engineering layer between **Human <-> AI Coding Agent <-> Software Implementation**, answering:

> **Are we still building the same thing?**
> **Where did the difference enter?**

These skills keep conversational flow light inside your coding agent while delegating canonical state, baselines, independent evidence collection, and deterministic differences to AsWish.

## Skill Map

Split on one axis — who invokes them:

### User-invoked (`disable-model-invocation: true`, zero idle context cost)

| Skill | Phase | Purpose |
| :--- | :--- | :--- |
| `/aswish-manifest` | Manifest | Grill ambiguities, align shared terms (`GLOSSARY.md`), and record `intent` + draft `changeset` without mutating Canonical Spec |
| `/aswish-baseline` | Confirm & Handoff | Review `changeset`, obtain explicit human `accept`/`reject`/`clarify`, verify Baseline, and export read-only `handoff` with Testing Seams |
| `/aswish-diff` | Difference | Collect independent workspace `evidence` (`Agent Claim != Evidence`) and compute deterministic `difference` neutrally |
| `/aswish-judge` | Adjust | Present differences neutrally for explicit human judgment (`acceptable` -> Evolution, `unacceptable` -> Revision, `unresolved`) |

### Model-invoked (reusable protocol guardrails)

| Skill | Purpose |
| :--- | :--- |
| `aswish-protocol-discipline` | Enforces Human Authority, Dual-Surface boundaries, Difference Neutrality, Evidence Independence, and CLI syntax whenever `.AsWish/` is present |

## Prerequisites

Build the headless CLI once from the AsWish repository root:

```bat
cli\_build_cli.bat
```

Output binary: `cli\bin\AsWish.CLI.exe`.
(Do not confuse with root `_build.bat` -> `bin\AsWish.exe`, which is the Windows desktop GUI.)

## Installation

Copy the folders under `tools/aswish-skills/skills/` into your agent's skill directory:

- **Claude Code / Codex / OpenCode / universal**: `<repo>/.agents/skills/` or `<repo>/.claude/skills/`
- **Cursor**: `<repo>/.cursor/skills/`
- **Gemini CLI**: `gemini skills install <path-to-aswish>/tools/aswish-skills/skills`
- **Antigravity**: workspace or global skills directory

## Typical Loop

```text
/aswish-manifest   -> grill & capture raw intent + draft ChangeSet (exploration surface)
/aswish-baseline   -> human decides -> freeze immutable Baseline -> export read-only Handoff
  [code with your preferred agent / TDD workflow]
/aswish-diff       -> collect independent workspace Evidence -> compute neutral Difference
/aswish-judge      -> human decides Evolution (new Baseline) or Revision (re-enter manifest)
```
