# Queen of the Nile

Turn-based, hex-grid *Risk*-inspired strategy game set in ancient Egypt, built on **Godot 4** with offline-first AI, strict two-tone branding (`#F2E8D8` Pale Cream & `#2B1D14` Dark Espresso), and deterministic simulation.

## Project Layout
- `project.godot` — Godot 4 project configuration (`GL Compatibility` renderer, adaptive portrait/landscape canvas scaling for Android & Windows).
- `docs/` — Canonical design, architecture, and multi-agent handoff specifications:
  - `docs/01-game-design-and-rules.md` — 42-Nome topology, 12 deities, Akhet/Peret/Shemu inundation loop, stealth pacts, Story Mode.
  - `docs/02-architecture-and-portability.md` — Godot 4 hex architecture, offline AI tiers, save/replay boundaries, store adapters.
  - `docs/03-handoff-matrix.md` — Ownership, interfaces, acceptance criteria, and branch conventions.
  - `docs/04-android-build-and-play.md` — Android keystore backup, debug APK sideload, and signed Google Play `.aab` runbook.
  - `docs/05-store-release-packet.md` — Google Play & Microsoft Store listing copy, asset mapping, privacy declaration, IARC guidance, and QA checklist.
- `branding/` — Official two-tone icons, animated emblem, banners, splash screens, and `branding/branding.md`.
- `export_presets.cfg` & `scripts/export_android.sh` — Android (Google Play `.aab` & Debug `.apk`) and Windows export presets with env-injected external keystore signing.
- `.github/workflows/godot-ci.yml` — Headless Godot 4 CI running determinism & UI smoke tests plus downloadable **Windows x64 `.exe`** and **Android Debug `.apk`** build artifacts on every push/PR.
- `sim/` — Headless, deterministic simulation core (zero scene-tree rendering dependencies):
  - `sim/schema/` — `DeityData`, `NomeData`, `SeasonConfig`, `StealthPact`, `TurnState`.
  - `sim/core/` — `DeityRegistry`, `BoardGenerator` (42 playable Nomes + 6 impassable terrain blockers), `MatchSimulator` (combat dice telemetry, fortify, monuments, pacts, seasonal economy), `StoryDirector` (Queen Hatshepsut 14-decree narrative), `DailyChallenge` (deterministic offline calendar challenge & streak tracker).
  - `sim/ai/ai_controller.gd` — Easy / Moderate / Hard offline AI scoring loop with 12 Patron Deity personalities and Royal Advisor Hint.
  - `sim/data/deities/` — All 12 balanced patron deity `.tres` resources (`ra`, `amun`, `osiris`, `isis`, `horus`, `anubis`, `seth`, `thoth`, `hathor`, `maat`, `sekhmet`, `bastet`).
  - `sim/data/seasons/` — `akhet.tres`, `peret.tres`, `shemu.tres`.
  - `sim/adapters/` — `StorageAdapter` (`user://` local saves & JSONL turn logs), `RecordsAdapter` (Hall of Pharaohs & Daily Challenge streaks), `SettingsAdapter`, `StoreAdapter`, and `GooglePlayStoreAdapter` (offline-safe Android Play Billing binding).
- `scenes/` & `ui/` — Playable two-tone UI vertical slice:
  - `ui/theme_palette.gd` — Strict Pale Cream / Dark Espresso theme generator with Light/Dark mode swap.
  - `ui/sound_fx.gd` — Zero-dependency procedural Egyptian audio synthesizer and Android haptic profiles with persisted mute/vibration toggles.
  - `scenes/main.tscn` & `scenes/main.gd` — Title screen with Quorfee branding lockup, 1P Story Mode, Daily Royal Challenge, 2–4P Hotseat sequential deity draft, Hall of Pharaohs, and Continue Saved Campaign.
  - `scenes/board_view.gd` — Tap-first 42-Nome pointy-top hex board with Android multi-touch pinch-zoom/pan, vector landmarks, Nile flood rendering, fortify highlights, 2-Tap strike confirmation reticle, and animated march arrows.
  - `scenes/game_screen.tscn` & `scenes/game_screen.gd` — Adaptive Portrait/Landscape HUD, standings bar, Between-Turns Round Recap, Battle Dice Readout, Diplomacy & Territory Trajectory Sparkline drawer, animated AI turn playback, Pass-the-Throne Hotseat handoff, and Story Decree / Victory modals.
- `tests/` — Headless automated test and balance scripts:
  - `tests/test_sim_determinism.gd` — Topology, deity immutability, Akhet lock, fortify, monuments, StoryDirector, DailyChallenge, Play adapter, deterministic replay, and save round-trip tests.
  - `tests/test_ui_smoke.gd` — Scene instantiation, Story Mode, Daily Royal Challenge, Round Recap, Territory Sparklines, Portrait/Landscape switching, Intel drawer, and 2P Hotseat draft + handoff checks.
  - `tests/sim_bench.gd` — Headless 500-game 4-deity balance harness with CSV export.
  - `tests/sim_bench_12_deities.gd` — Headless 600-game round-robin balance regression gate across all 12 patron deities.

## Running Headless Checks & Balance Harnesses
```bash
# Import project resources / class cache
godot --headless --path . --import

# Run simulation determinism & topology tests
godot --headless --path . --script res://tests/test_sim_determinism.gd

# Run UI scene smoke test
godot --headless --path . --script res://tests/test_ui_smoke.gd

# Run 500-game 4-deity balance benchmark (writes user://sim_bench_results.csv)
godot --headless --path . --script res://tests/sim_bench.gd

# Run 600-game all-12-deity balance sweep (writes user://sim_bench_12_deities.csv)
godot --headless --path . --script res://tests/sim_bench_12_deities.gd
```
