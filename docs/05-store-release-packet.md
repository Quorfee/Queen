# Store Release & Compliance Handoff Packet (Google Play & Microsoft Store)

Prepared for **Gemini (Packaging & Store Ops)** and **Claude (Windows / Microsoft Store)** per [`docs/03-handoff-matrix.md`](03-handoff-matrix.md).

---

## 1. Product Identifiers & Metadata
| Field | Google Play (Android) | Microsoft Store (Windows) |
| :--- | :--- | :--- |
| **Title** | Queen of the Nile | Queen of the Nile |
| **Publisher** | Quorfee | Quorfee |
| **Package / Identity** | `com.quorfee.queenofthenile` | `Quorfee.QueenOfTheNile` |
| **Initial Version** | `0.1.0` (`versionCode: 1`) | `0.1.0.0` (x64) |
| **Primary Category** | Games → Strategy | Games → Strategy |
| **Connectivity** | 100% Offline-First (no network required) | 100% Offline-First (no network required) |

### Short Description (78 / 80 chars)
> Unite 42 ancient Egyptian Nomes under 12 patron deities in offline hex strategy.

### Full Store Description
> Command Upper and Lower Egypt across a canonical **42-Nome hex map** split by the living Nile.
>
> **Queen of the Nile** blends classic territory-control warfare with ancient Egyptian seasonal strategy, patron deity drafting, and covert border diplomacy — built **100% offline-first** with zero forced accounts or ads.
>
> **Key Features**
> - **Single-Player Story Mode:** Rule as Queen Hatshepsut against 3 rival AI nomarchs, making royal decree choices, launching expeditions to Punt, and raising monumental works at sacred sites.
> - **1–4 Player Hotseat & Sequential Deity Draft:** Draft from **12 distinct patron deities** (*Ra, Amun, Osiris, Isis, Horus, Anubis, Seth, Thoth, Hathor, Ma'at, Sekhmet, Bastet*), each reshaping combat rolls, rerolls, farmer recovery, improvement costs, catastrophe risk, and stealth exposure.
> - **Living Nile Seasons (Akhet · Peret · Shemu):** Flooded Akhet crossings lock Nile marches while enriching silt; Peret restores farmhands; Shemu harvests feed armies — or trigger famine if agricultural Nomes are ravaged by war.
> - **Open & Stealth Border Pacts:** Trade with Libya, Nubia, Phoenicia, the Levant, and Punt—or risk covert pacts that surface rumors and scandals if exposed.
> - **Two-Tone Papyrus & Espresso UI:** Crisp Light & Dark modes, adaptive portrait/landscape layout, native touch pinch-zoom, and synthesized Egyptian sound cues.

---

## 2. Branding Asset Mapping
All canonical assets live under [`branding/`](../branding/branding.md):
- **Google Play Hi-Res App Icon (512×512):** `branding/icons/queen-of-the-nile-icon-512x512.png`
- **Adaptive Icon Foreground / Background:** `branding/icons/queen-of-the-nile-icon-512x512.png` / `branding/icons/queen-of-the-nile-icon-dark-512x512.png`
- **Store Feature Graphic / Hero Banner (1280×400 → crop/pad to 1024×500 for Play):** `branding/banners/queen-of-the-nile-by-quorfee/queen-of-the-nile-by-quorfee-banner-icon-left.png`
- **Portrait Splash / Store Phone Promo (1080×1920):** `branding/splash/queen-of-the-nile-by-quorfee/queen-of-the-nile-by-quorfee-splash-icon-above.png`
- **Animated Social / Store Preview:** `branding/animated/queen-of-the-nile-animated.gif`

---

## 3. Data Safety, Privacy & Permissions Declaration
- **Data Collected:** None. All match saves (`user://queen_autosave.tres`) and turn logs (`user://queen_turn_log.jsonl`) remain strictly on-device.
- **Data Shared with Third Parties:** None.
- **Advertising / Tracking SDKs:** None.
- **Android Permissions:** `permissions/internet=false` in `export_presets.cfg` by default (zero dangerous permissions; optional Google Play Billing plugin will add standard `com.android.vending.BILLING` only when SKUs are activated).

---

## 4. Content & Age Rating Guidance (IARC)
- **Violence:** Abstract/board-game military conflict (numeric troop counts and dice rolls only; no blood, gore, or realistic depictions of violence).
- **User Interaction / UGC:** Offline pass-and-play only; no online chat, no user-generated content sharing.
- **Expected Ratings:** ESRB **Everyone (E)** · PEGI **3 / 7** · USK **0 / 6**.

---

## 5. Cross-Platform QA Sign-Off Checklist
- [ ] `godot --headless --path . --script res://tests/test_sim_determinism.gd` passes (19/19 assertions).
- [ ] `godot --headless --path . --script res://tests/test_ui_smoke.gd` passes (Story Mode, Portrait/Landscape, 2P Hotseat, Intel drawer).
- [ ] `godot --headless --path . --script res://tests/sim_bench.gd` & `sim_bench_12_deities.gd` complete with balanced win distributions.
- [ ] Android Debug `.apk` (from CI artifact) installs and runs offline in Airplane Mode across portrait & landscape rotation.
- [ ] Android Release `.aab` signed with external release keystore passes Google Play Console pre-launch report.
- [ ] Windows `.exe` (from CI artifact) launches cleanly on Windows 10/11, supports wheel zoom & window resizing, and passes MSIX packaging checks.
