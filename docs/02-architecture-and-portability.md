# Architecture & Portability

## Engine & Grid
- **Engine:** Godot 4.x (GDScript-first for smooth Android + Windows export parity).
- **Board:** Cube/axial hex coordinates (`Vector2i`) for exact adjacency and distance, masked to 42 Nomes.
- **Rule:** Never mutate shared `.tres` templates at runtime; deep-duplicate into a `TurnState` per match.

## Offline AI Tiers
- **Easy:** Local opportunism with high score noise; over-commits troops; ignores seasonal famine timing.
- **Moderate:** Weighted territory/resource/religious scoring; respects inundation movement rules and granary thresholds.
- **Hard:** Adds counterattack threat estimation, choke-point valuation, and tighter commitment sizing without cheating on dice.

## Persistence & Platform Adapters
- Local-first saves and turn logs (`user://`).
- Keep billing, cloud sync, achievements, and store telemetry behind swappable adapter interfaces.
- Back up the Android release keystore outside the repo; losing it blocks future Play Store updates.
