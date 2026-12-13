# Upstream port v0.9.160..v0.9.185 (2026-12-13)

Held sync PR: #55. `port:` lines: `plugins/pstack/omp/index.mjs`, `plugins/pstack/skills/poteto-mode/references/omp-tools.md`.

## Decisions

- **One PR on top of `scripts/sync.sh v0.9.185`.** The wake-up verdict only matters with the synced skills, which now ask whether "the session can wake itself after the turn ends" (autonomous-run, autopilot-full, shipping, babysit's `loop`). Version stays `0.9.185-omp.1`.
- **`index.mjs`: nothing to port.** Upstream moved its sheet reader into `lib/model-sheet.mjs`; same `session hook: off` behavior. This fork has no runtime extension and keeps `rule:pstack-routing` in `disabledExtensions`.
- **`omp-tools.md` `comment-sicko` row: nothing to port.** Upstream tells runtimes without the agent to read `poteto-mode/references/agents/comment-sicko.md`; this fork ships `agent: "comment-sicko"`, whose body matches that file.
- **`omp-tools.md` `loop` row: ported with the opposite verdict.** Upstream counts OMP as unable to wake itself because only the user starts `/loop`. The `ScheduleWakeup` row now states the verdict: able while the session stays open, through a plain `bash` `sleep` call that OMP backgrounds after 60 s. Not `&`: OMP docs say a quick unattended `&` success need not start a turn.
- **Evidence, OMP 19.6.0:** `omp -p --mode json` with haiku, one `bash` call `sleep 70; echo WAKE-TOKEN`, timeout 100, told to reply `STARTED`, end its turn and never call `wait`. Events: one `bash` call, `agent_end` after `STARTED`, then a second `agent_start` that replied `WOKE`. Docs: `omp://rpc.md` (a backgrounded `bash` result starts a follow-up turn), `omp://settings.md` `async.printWake`. Paseo runs OMP as `--mode rpc-ui`.
