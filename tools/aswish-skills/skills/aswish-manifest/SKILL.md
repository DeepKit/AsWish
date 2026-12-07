---
name: aswish-manifest
description: Manifest raw human wish into an anchored AsWish candidate intent and draft ChangeSet via focused grilling, without touching Canonical Spec.
disable-model-invocation: true
---

# AsWish Manifest

Turn a fuzzy wish into an anchored candidate intent and draft ChangeSet while staying strictly on the **Exploration Surface**.

Follow `aswish-protocol-discipline` throughout.

## Process

### 1. Ground in Workspace Reality

- Confirm the target `<project-dir>` and verify whether `<project-dir>/.AsWish/` exists.
- If `.AsWish/` does not exist, ask the user before running:
  ```text
  AsWish.CLI.exe init <project-dir>
  AsWish.CLI.exe scan <project-dir>
  ```
- Read `.AsWish/project-spec.yaml` and the relevant projection tree(s) under `.AsWish/trees/` (`function-tree.yaml`, `module-tree.yaml`, `view-tree.yaml`, `data-tree.yaml`), plus `GLOSSARY.md` if the repo has one.

### 2. Grill Before Anchoring

Ask concise, decision-focused questions — one branch at a time — until the wish has a clear boundary:
- **Which projection(s) are affected?** (`function` behavior, `module` ownership, `view` UI/workflow, `data` schema/state/migration)
- **What is explicitly `NotDoing`?** (files, behaviors, or modules that MUST NOT change)
- **Shared terminology:** If a domain term is ambiguous or overloaded, propose a crisp term and (with user agreement) record it in `GLOSSARY.md` lazily.
- **Keep fog honest:** If part of the problem cannot yet be phrased as a concrete question, leave it visibly unknown instead of fabricating certainty.

### 3. Record Intent & Draft ChangeSet (Non-Committing)

Once the human confirms the target `node-id`, `tree` (`function|module|view|data`), and concise intent wording:

1. Record raw human intent:
   ```text
   AsWish.CLI.exe intent <project-dir> <node-id> <tree> "<user_intent>"
   ```
2. Generate the structured candidate ChangeSet:
   ```text
   AsWish.CLI.exe changeset <project-dir> <node-id> <tree> "<user_intent>"
   ```
3. Report the created ChangeSet ID and file paths (`.AsWish/llm/candidate-intent.yaml`, `.AsWish/llm/change-set.yaml`).

## Stop Condition

STOP here. Do NOT run `changeset accept`, do NOT edit `.AsWish/trees/`, and do NOT start implementing code. Tell the user they can run `/aswish-baseline` when ready to review and commit the ChangeSet.
