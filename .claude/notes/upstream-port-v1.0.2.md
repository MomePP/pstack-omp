# Upstream port v0.9.188..v1.0.2 (2026-12-25)

Held sync PR: #61. `port:` line: `omp-tools.md`. v1.0.0 and v1.0.1 had nothing to port.

## Decisions

- **Ported the Autopilot program store row.** `autopilot-full.md` keeps the program objective and decision trail in `~/.claude/orchestrate/<slug>/`. Upstream now sends OMP to `pstack/orchestrate/<slug>/` under the Git common directory. `rule://pstack-omp-tools` overrides upstream's mapping and had no row for that path, so OMP would have kept writing to `~/.claude`.
- **Same location as upstream, not an `~/.omp` path.** Linked worktrees share it, and it sits beside the `pstack/resume/` store that pause and pickup already use.
- **Port on `main`, not on top of the sync.** The playbook on `main` already names the path. Version `1.0.1-omp.2`; the sync then moves it to `1.0.2-omp.1`.
