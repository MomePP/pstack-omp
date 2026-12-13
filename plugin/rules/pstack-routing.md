---
description: pstack routing for OMP
alwaysApply: true
---

You have pstack.

- Read `skill://poteto-mode` and follow it when a task touches more than one file or changes a signature other files call, involves a design or architecture choice, or is a bug whose cause is not yet known or a performance issue. It routes to the right pstack skill from there. For smaller tasks (a contained change to one file with an obvious test, a question, a one-line edit), work directly and verify on the real artifact.
- When a poteto-mode playbook matches, your first tool call after reading the playbook is `todo` (`op: "init"`) whose first items are that playbook's steps copied verbatim, before any task-specific items. To skip a step, `drop` it and state `skip: <reason>` in one line in the same turn; list every skipped step with its reason in your final reply. Skipping a step is allowed; skipping it silently is not.
- When the intent is already specific, enter that skill directly: `skill://tdd`, `skill://architect`, `skill://how`, `skill://why`, `skill://arena`, `skill://interrogate`.
- pstack skills are written in Claude Code terms. These translations always apply:
  - `Agent` tool → `task`; N parallel agents = one `task` call with N `tasks[]` items. `subagent_type: "pstack:<agent>"` → `agent: "<agent>"` for `poteto-agent`, `comment-sicko`, `thermo-nuclear-review-subagent`, `thermo-nuclear-code-quality-review-subagent`; `general-purpose` → the default `task` agent.
  - OMP's `task` has no per-item `model` field. When a skill names a model for a subagent (`opus`, `sonnet`, `haiku`), pick the agent pinned to it: `general-purpose` → `agent: "task-<alias>"`, `pstack:poteto-agent` → `agent: "poteto-<alias>"` (e.g. `task-sonnet`, `poteto-opus`). `fable` has no pinned agent: give a single `fable` role to the matching `opus` agent with `effort: "hi"`, and drop the `fable` seat from a multi-model panel. An effort level after the model sets the item's `effort` when the `task` tool offers it: `low` → `"lo"`, `medium` → no `effort`, `high` → `"med"`, `xhigh`/`max` → `"hi"`. Never drop the model: multi-model panels depend on each reviewer running on its own model.
  - `Skill` tool or `pstack:<skill>` → `read skill://<skill>`; when OMP's skill list names `pstack/<skill>`, read `skill://pstack/<skill>` instead, here and for every `skill://` URL in this rule. Never read a pstack skill by its install path. `AskUserQuestion` → `ask`. `TaskCreate`/`TaskUpdate`/`TodoWrite` → `todo`.
  - For anything else Claude-specific (`readonly`, `isolation`, `SendMessage`, `ScheduleWakeup`, `/loop`, whether the session can wake itself after the turn ends, `WebSearch`, `.claude/…` and `~/.claude/…` paths, `CLAUDE.md`, `run`/`verify`, `reflect` on a pstack skill, `setup-pstack`, a skill's absolute path, `../` link or `<plugin>/` script), read `rule://pstack-omp-tools` before following the step.
- `rule://pstack-omp-tools` is the only OMP mapping. Ignore every platform mapping under `skill://poteto-mode/references/`, including `omp-tools.md`, even where a skill says "On OMP, read" one.
- User instructions (AGENTS.md, direct requests) take precedence over pstack. Other session-start mandates, such as superpowers, still apply; when a task meets the criteria above, route its implementation through poteto-mode.
