# Store Release & Compliance Handoff Packet (Google Play & Microsoft Store)

Prepared for **Google Play Console** and **Microsoft Partner Center** per [`docs/03-handoff-matrix.md`](03-handoff-matrix.md).

---

## 1. Product Identifiers & Metadata
| Field | Google Play (Android) | Microsoft Store (Windows) |
| :--- | :--- | :--- |
| **Title** | Queen of the Nile | Queen of the Nile |
| **Publisher** | Quorfee | Quorfee |
| **Package / Identity** | `com.quorfee.queenofthenile` | `Quorfee.QueenOfTheNile` |
| **Target Release Version** | `0.5.0` (`versionCode: 5`) | `0.5.0.0` (x64 MSIX & Portable ZIP) |
| **Primary Category** | Games → Strategy | Games → Strategy |
| **Connectivity** | 100% Offline-First (no network required) | 100% Offline-First (no network required) |
| **Privacy Policy URL** | `https://github.com/Quorfee/Queen/blob/main/PRIVACY.md` | `https://github.com/Quorfee/Queen/blob/main/PRIVACY.md` |

### Short Description (78 / 80 chars)
> Unite 42 ancient Egyptian Nomes under 12 patron deities in offline hex strategy.

### Full Store Description
> Command Upper and Lower Egypt across a canonical **42-Nome hex map** split by the living Nile.
>
> **Queen of the Nile** blends classic territory-control warfare with ancient Egyptian seasonal strategy, patron deity drafting, and covert border diplomacy — built **100% offline-first** with zero forced accounts, zero ads, and zero tracking.
>
> **Key Features**
> - **Single-Player Hatshepsut Story Mode (14 Decrees):** Rule as Queen Hatshepsut against 3 rival AI nomarchs with 14 New Kingdom royal decree events, Punt expeditions, Deir el-Bahari monumental works, and campaign progress tracking.
> - **Offline Daily Royal Challenge & Hall of Pharaohs:** Play a deterministic calendar-seeded match each day with a rotating featured Patron Deity, weekend Hard Trials, and consecutive-day streak tracking.
> - **1–4 Player Hotseat & 12 Balanced Patron Deities:** Draft from **12 distinct patron deities** (*Ra, Amun, Osiris, Isis, Horus, Anubis, Seth, Thoth, Hathor, Ma'at, Sekhmet, Bastet*), each with unique combat/economy modifiers and distinct AI strategic personalities.
> - **Living Nile Seasons (Akhet · Peret · Shemu):** Flooded Akhet crossings lock Nile marches while enriching silt; Peret restores farmhands; Shemu harvests feed armies — or trigger famine and frontier raids if agricultural Nomes or borders are neglected.
> - **Open & Stealth Border Diplomacy:** Trade with Libya, Nubia, Phoenicia, the Levant, and Punt for Gold, Cedar, Copper, and Luxuries — or deploy Royal Scouts to unmask rival stealth pacts and invoke Ma'at's Judgment.
> - **Tactical Polish & Two-Tone Papyrus UI:** 2-Tap strike confirmation with live odds preview, Royal Advisor Hint, Between-Turns Round Recap, Territory Trajectory sparklines, Light & Dark modes, adaptive portrait/landscape layout, native touch pinch-zoom, Android haptics, and synthesized Egyptian harp audio.

---

## 2. Store Listing & Packaging Asset Mapping
All canonical branding assets live under [`branding/`](../branding/branding.md), and exact store-dimension exports are generated reproducibly via `python3 scripts/generate_store_assets.py` into `packaging/` (excluded from `.pck` via `packaging/.gdignore` and `export_presets.cfg`):

### Google Play Console (`packaging/google-play/`)
- **Hi-Res App Icon (512×512 RGB):** `packaging/google-play/app-icon-512x512.png`
- **Feature Graphic (1024×500 RGB):** `packaging/google-play/feature-graphic-1024x500.png`
- **Adaptive Launcher Icons (in APK/AAB):** `branding/icons/queen-of-the-nile-icon-512x512.png` (foreground) / `branding/icons/queen-of-the-nile-icon-dark-512x512.png` (background)
- **Portrait Promo / Splash (1080×1920):** `branding/splash/queen-of-the-nile-by-quorfee/queen-of-the-nile-by-quorfee-splash-icon-above.png`
- **Animated Social / Store Preview:** `branding/animated/queen-of-the-nile-animated.gif`

### Microsoft Store / Windows MSIX (`packaging/msix/`)
- **Manifest Template:** `packaging/msix/AppxManifest.xml` (packaged via `scripts/package_msix.ps1` and automated in `.github/workflows/release.yml`)
- **Store Listing Icon (300×300):** `packaging/msix/Assets/Square300x300Logo.png`
- **MSIX Package Tiles:** `StoreLogo.png` (50×50), `Square44x44Logo.png` (44×44), `Square150x150Logo.png` (150×150), `Wide310x150Logo.png` (310×150), `SplashScreen.png` (620×300)

---

## 3. Data Safety, Privacy & Permissions Declaration
Canonical policy: [`PRIVACY.md`](../PRIVACY.md)

- **Data Collected:** None. All match saves (`user://queen_autosave.tres`, `user://queen_slot_*.tres`), Hall of Pharaohs career records (`user://hall_of_pharaohs.json`), settings (`user://settings.cfg`), and turn logs (`user://queen_turn_log.jsonl`) remain strictly on-device.
- **Data Shared with Third Parties:** None.
- **Advertising / Tracking SDKs:** None.
- **Android Permissions:** `permissions/internet=false` and `permissions/vibrate=true` (`android.permission.VIBRATE` for optional tactile haptics; zero dangerous permissions). Optional Google Play Billing plugin will add standard `com.android.vending.BILLING` only when SKUs are activated.

---

## 4. Content & Age Rating Guidance (IARC)
- **Violence:** Abstract/board-game military conflict (numeric troop counts and dice rolls only; no blood, gore, or realistic depictions of violence).
- **User Interaction / UGC:** Offline pass-and-play only; no online chat, no user-generated content sharing.
- **Expected Ratings:** ESRB **Everyone (E)** · PEGI **3 / 7** · USK **0 / 6**.

---

## 5. Cross-Platform QA Sign-Off Checklist
- [x] `godot --headless --path . --script res://tests/test_sim_determinism.gd` passes (all topology, economy, diplomacy, StoryDirector, AI, and DailyChallenge assertions).
- [x] `godot --headless --path . --script res://tests/test_ui_smoke.gd` passes (IntroScreen, Story Mode, Daily Challenge, Round Recap, Territory Sparklines, Portrait/Landscape, 2-Tap safety, 2P Hotseat).
- [x] `godot --headless --path . --script res://tests/sim_bench.gd` & `sim_bench_12_deities.gd` complete with 0% draws and all 12 deities balanced inside `[16.0%, 35.0%]` (18.5%–33.0%).
- [x] Windows `.exe` + `.zip` and `.msix` packaging scripts & CI workflow configured in `.github/workflows/release.yml`.
- [ ] Android Debug `.apk` (from CI artifact) verified manually on physical Android device in Airplane Mode across portrait & landscape rotation.
- [ ] Android Release `.aab` signed with external release keystore (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_USER`, `ANDROID_KEYSTORE_PASSWORD` GitHub Secrets) uploaded to Google Play Console Internal Testing & pre-launch report.
- [ ] Windows `.msix` submitted to Microsoft Partner Center (Store signs automatically on submission; update `Publisher` CN in `packaging/msix/AppxManifest.xml` to match Partner Center identity before store upload).
