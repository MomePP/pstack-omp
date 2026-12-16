# Upstream port v0.9.185..v0.9.188 (2026-12-17)

Held sync PR: #57. `port:` lines: `omp/index.mjs`, `omp/model-guard.mjs`, `omp-tools.md`.

## Decisions

- **`index.mjs` and `model-guard.mjs`: nothing to port.** Upstream added a `tool_call` guard that refuses a `poteto-agent` dispatch without a per-call `model` when `task.perCallModel` is on and the sheet names concrete models. This fork runs no extension and routes models through pinned agents, so the guard has no counterpart. The `adapter` text is unchanged.
- **`omp-tools.md`: only the `## Model names` line changed** (pass the sheet's selector as `model` when `task.perCallModel` is on). Never ported; see omp-mapping-precedence.md.
- **Ported a correction instead:** both rules and the README said `task` has no per-item `model` field since OMP 18.8.2. OMP 19.7.0 documents it behind `task.perCallModel` (`omp://tools/task.md`); it is `off` here. The rules now say never to pass it, since the pinned agents work in either mode. Version `0.9.185-omp.2`.
- **Port on `main`, not on top of the sync.** Nothing here needs the new skills (`orca-seats.md` is a Claude Code panel reference).

## Sync holds only on ported parts (same day)

- **Why syncs stopped on small changes:** `port:` compared whole-file blobs, so any edit to `omp/*.mjs` or `omp-tools.md` held the sync, including code this fork never ports.
- **Choice:** `ported_part` in `scripts/sync.sh` hashes what the fork ports: whole agent and hook-context files, the prompt text `index.mjs` builds (the `adapter` template, the `mandate` line, the `instructions()` body, the `systemPrompt:` line), and `omp-tools.md` without `## Model names`. Other `omp/*.mjs` is skipped. The review caught that hashing the `adapter` alone missed a new mandate file, extra prompt text and the main-only check; an escaped backtick could end the template early; an empty watched file blocked `--ack`. When the `adapter` cannot be found, the sync prints `port: … (ported part not found …)` and `--ack` refuses, so an upstream restructure still holds.
- **Replay over v0.9.138..v0.9.188** (for each adjacent tag pair, `--ack` the older then sync the newer against a full local clone, with the old and the new script): old held at 142, 146, 160, 177, 178, 186; new at 142, 146, 160, 177. The dropped two are the `index.mjs` sheet-reader refactor (no port, per upstream-port-v0.9.185.md) and this release's guard.
- **Rejected:** never holding (auto-merge always, a tracking issue for ports), because rules could lag the skills; holding only on agents and hook text, because v0.9.160 and v0.9.177 were real `omp-tools.md` / `adapter` ports.
- **Known gap:** an upstream model-section change that this fork should mirror will not hold the sync. Three ports so far chose not to mirror it.
