# Upstream port v0.9.157..v0.9.160 (2026-12-01)

Held sync PR: #50. Upstream change: b15f9d8 "Read pstack skills through skill:// URLs on OMP" (pstack-claude #572), touching `omp/index.mjs` and `omp-tools.md`.

## Decisions

- **Port on `main`, not on top of the sync.** The port names no skill or panel that v0.9.159 lacks, so `scripts/check.sh` passes on `main` alone. After it merges, the sync run finds nothing to port and arms auto-merge on #50. Version `0.9.159-omp.2`.
- **Ported into `rule://pstack-omp-tools`:**
  - `Skill` row decides the URL up front: `skill://pstack/<skill>` when the skill list names `pstack/<skill>`, else `skill://<skill>`. Replaces the old after-the-fact `[Skill file: …]` path check. Never read a skill by its install path (`tools.restrictedFolders` prompts on every read and refuses headless subagents).
  - New rows: poteto-mode's absolute path and the `worker.md` kickoff line become poteto-mode's URL; relative `../` links resolve to the landed skill's URL; `<plugin>/skills/<name>/<path>` scripts run as `node "$(realpath skill://<name>)/<path>"` from the repo cwd.
  - `reflect` row: the edited copy takes the bare name, pstack's own invocations read `skill://pstack/<skill>`.
- **Routing rule** carries the `pstack/<skill>` fallback for every `skill://` URL in it, and sends absolute paths, `../` links and `<plugin>/` scripts to `rule://pstack-omp-tools`.
- **`scripts/check.sh`** accepts `skill://pstack/<name>` and validates `<name>`; before, it reported `skill://pstack` as an unknown skill.
- **Observed on OMP 19.4.0:** `read skill://why/../poteto-mode/references/codex-tools.md` resolves to `why/poteto-mode/references/codex-tools.md` (not found), so `..` in a `skill://` URL must never be used. `realpath skill://poteto-mode` prints the plugin cache path.
- **Not ported:** upstream's model section and the `session hook` text in `omp-tools.md`; this fork keeps model-pinned agents and `rule:pstack-routing` in `disabledExtensions` (see omp-mapping-precedence.md).
