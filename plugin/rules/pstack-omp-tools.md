---
description: Claude Code → OMP mapping for pstack skills; read before following a step that names a Claude tool, pstack agent or skill, model alias, or Claude path
---

# pstack on OMP

pstack skills name Claude Code tools, agents, models, and paths. On OMP use these equivalents. Every other instruction in the skill stands as written.

| pstack / Claude Code | OMP |
|---|---|
| `Skill` tool, `pstack:<skill>`, `/<skill>` | `read skill://<skill>`, or `skill://pstack/<skill>` when OMP's skill list names `pstack/<skill>`; the user types `/skill:<skill>`. OMP gives the bare name to one copy, the highest-precedence one, and names pstack's copy `pstack/<skill>` only when another skill holds the bare name: a project's `.omp/skills/<skill>/` or `.claude/skills/<skill>/`, another plugin's skill, or a `reflect` copy. A file inside a skill is its URL followed by `/<path>`. Never read a pstack skill by its path in the plugin install: a `tools.restrictedFolders` entry can cover it, so every read asks for approval and a subagent without a UI is refused |
| poteto-mode's absolute path in a `poteto-agent` prompt; the kickoff line `Read <path>/worker.md before anything else.` | poteto-mode's URL: `Read skill://poteto-mode/worker.md before anything else.` (`skill://pstack/poteto-mode/worker.md` when the list names `pstack/poteto-mode`) |
| a relative link in a skill, such as `../<name>/SKILL.md` or `../poteto-mode/references/<file>` | resolve it against the directory of the skill that holds it, then read the result through the URL of the skill it lands in: `skill://<name>`, `skill://poteto-mode/references/<file>`. Never put `..` in a `skill://` URL; OMP does not resolve it and reads the wrong file |
| `<plugin>/skills/<name>/<path>`, a script under the installed plugin | run it by its physical path from the repository's working directory: `node "$(realpath skill://<name>)/<path>"`. Do not `cd` into the skill: a restricted folder matches a `bash` call by its working directory, not its command text |
| `Agent` / `Task` tool with `subagent_type: "pstack:poteto-agent"` | `task` with `agent: "poteto-agent"`. N parallel agents = one `task` call with N `tasks[]` items |
| `subagent_type: "pstack:comment-sicko"` | `task` with `agent: "comment-sicko"`; pass the scope; no isolation, because it needs the uncommitted changes |
| `subagent_type: "pstack:thermo-nuclear-review-subagent"`, `"pstack:thermo-nuclear-code-quality-review-subagent"` | `task` with `agent: "thermo-nuclear-review-subagent"` or `agent: "thermo-nuclear-code-quality-review-subagent"`; `thermos` runs both in one `tasks[]` batch |
| `general-purpose`, `Explore`, `Plan` | the default `task` agent; `scout` for read-only exploration; `task-<alias>` when the skill names a model |
| `readonly: true` | say "do not edit files" in the task; prefer a read-only agent (`scout`, `reviewer`) where it fits |
| `run_in_background: true` | OMP tasks run asynchronously and their results arrive on their own; never poll |
| `SendMessage` to a running agent | `write agent://<id>` |
| `isolation: "worktree"` | the `task` tool's isolation option when it offers one; otherwise give each writing worker its own output directory |
| `AskUserQuestion` | `ask` |
| `TaskCreate` / `TaskUpdate` / `TodoWrite`, the `todo.md` fallback | `todo` (always available on OMP; never write `todo.md`). A playbook step's `skip: <reason>` = `drop` the step and state the reason in the same turn |
| `ScheduleWakeup` | an `async` `bash` job `sleep <seconds>` with `timeout` set above `<seconds>` (OMP caps it at 3600), whose completion wakes you; never sleep-poll |
| `/loop`, the `loop` skill | to pace your own re-checks, the `ScheduleWakeup` row; for a prompt the user wants repeated, give them OMP's interactive `/loop [count\|duration] [--while\|--until '<command>'] [prompt]` line to type |
| `WebSearch`, `WebFetch` | `web_search`; `read <url>` for a known page |
| `~/.claude/projects/<encoded-cwd>/` transcripts | `~/.omp/agent/sessions/<encoded-cwd>/` session files; `history://<id>` for registered agents |
| `run`, the project `verify` skill | run the program directly and observe its output; drive a web UI with the session's browser tools; look for a project verify skill under `.omp/skills/verify/` first, then `.claude/skills/verify/` and `.agents/skills/verify/` |
| `.claude/skills/<name>/`, a project or personal skill a pstack skill writes or looks for (`create-verification-skill`, `maintain-verification-skill`, `create-formal-verification-skill`, `maintain-formal-verification-skill`, `automate-me`) | write a project skill to `.omp/skills/<name>/SKILL.md` and a personal one to `~/.omp/agent/skills/<name>/SKILL.md` (`~/.omp/profiles/<profile>/agent/skills/` under a named profile), directly under the skills folder, because OMP skips a skill nested in a category directory or missing `description` frontmatter. Look for project skills under `.omp/skills/` first, then `.claude/skills/` and `.agents/skills/`; look for personal ones in that agent skills folder, then `~/.claude/skills/`. A formal verification skill is named for the area it verifies |
| `reflect` editing a pstack skill | never edit the installed plugin. Before approval, name the destination: `.omp/skills/<skill>/` for a project copy, `~/.omp/agent/skills/<skill>/` (or the named profile's folder) for a personal one. After approval, copy the skill folder there and edit the copy. OMP reads `~/.claude/skills/` only when `skills.enableClaudeUser` is on, `enabledProviders` lists `claude`, or `CLAUDE_CONFIG_DIR` is set. OMP then gives the copy the bare name and lists pstack's as `pstack/<skill>`, so pstack's own invocations read `skill://pstack/<skill>` per the `Skill` row, and the copy runs only when the user or the catalog invokes the bare name |
| `plugin-dev:skill-development` | OMP skill conventions: `skills/<name>/SKILL.md` with `name` and `description` frontmatter |
| `CLAUDE.md`, "your instructions file" | `~/.omp/agent/AGENTS.md` (user), `.omp/AGENTS.md` or `AGENTS.md` (project) |
| model aliases `opus`, `sonnet`, `haiku` on a subagent | the agent pinned to that alias: `task-<alias>` for `general-purpose`, `poteto-<alias>` for `pstack:poteto-agent`. `task` has no per-item `model` field (removed in OMP 18.8.2). Each pinned agent runs on the same-named `modelRoles` entry. An effort after the alias (`opus @xhigh`) sets the item's `effort` when the `task` tool offers it: `low` → `"lo"`, `medium` → no `effort`, `high` → `"med"`, `xhigh`/`max` → `"hi"`. `lo`, `med` and `hi` pick the model's lowest, middle and highest level, capped at `task.maxEffort` |
| model alias `fable` on a subagent | no pinned agent. A single `fable` role (poteto-mode's `strongest judgment`) runs on `poteto-opus` or `task-opus` with `effort: "hi"`; a multi-model panel drops its `fable` seat |
| `setup-pstack`, the `pstack-models.md` sheet | bind the `opus`, `sonnet`, `haiku` roles under `modelRoles` in `~/.omp/agent/config.yml`, using only models `omp models` lists and keeping every other key. Never write `~/.omp/pstack-models.md`; nothing reads it. To turn routing off, add `rule:pstack-routing` to `disabledExtensions`; `omp plugin disable pstack@pstack-omp` turns off all of pstack |

- The `recall` and `reflect` skills are pstack workflows, not OMP's memory tools of the same names.
- Read `skill://typescript-best-practices` before editing `*.ts` or `*.tsx` files. Upstream loads it through `paths:` frontmatter, which OMP does not honor.
- Diverse-model panels (`arena`, `interrogate`) stay diverse only while their aliases resolve to different models. If a role is unbound or several aliases point at one model, say in the verdict that diversity was reduced.
