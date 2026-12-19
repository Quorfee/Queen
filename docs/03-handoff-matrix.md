# Multi-Agent Handoff Matrix

| Workstream | Owner | Primary Deliverables | Exit Criteria |
| :--- | :--- | :--- | :--- |
| Simulation & Balance | Repo Seed (this zip) | Schemas, deity `.tres`, AI scoring, `sim_bench.gd` | Headless 500-game run completes with CSV output |
| Android App & Play | Antigravity | Tap-first hex UI, portrait/landscape layout, `.aab` export, billing adapter | Signed internal test build runs offline on Android |
| Windows App & Store | Claude | Desktop controls, scaling, MSIX/Store packaging, sim parity tests | Windows build passes headless + UI smoke checks |
| Packaging & Store Ops | Gemini | Store copy, ratings/compliance checklist, release runbooks, QA sign-off | Release packet approved for Play & Microsoft Stores |

## Interface Contracts
- Do not change `TurnState`, `NomeData`, `DeityData`, or `StealthPact` field names without a migration note in `docs/`.
- Keep `sim_bench.gd` free of scene-tree rendering dependencies.
