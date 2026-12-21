# Privacy Policy — Queen of the Nile

**Effective Date:** December 21, 2026  
**Publisher:** Quorfee  
**Products:** Queen of the Nile for Android (`com.quorfee.queenofthenile`) and Windows (`Quorfee.QueenOfTheNile`)

## Summary
**Queen of the Nile** is built **100% offline-first**. We do **not** collect, transmit, sell, or share any personal data, analytics, advertising identifiers, location data, or telemetry.

## Data Collection & Storage
- **Personal Information:** None collected. No account registration, login, or cloud profile is required to play.
- **Local On-Device Storage Only:** Campaign save slots (`queen_autosave.tres`, `queen_slot_*.tres`), Hall of Pharaohs career records & Daily Royal Challenge streaks (`hall_of_pharaohs.json`), user preferences (`settings.cfg`), and local turn logs (`queen_turn_log.jsonl`) are stored strictly on your device inside the application's private user-data directory (`user://`). Uninstalling the app removes this local data.
- **Third-Party SDKs & Advertising:** None. The application contains no ad networks, tracking libraries, or third-party analytics SDKs.

## Device Permissions
- **Android:**
  - `android.permission.VIBRATE` — Used solely for optional tactile haptic feedback during gameplay (can be disabled anytime via the in-game `Vib` toggle).
  - **No Internet Permission (`permissions/internet=false`)** in the base offline build.
- **Windows:** Standard desktop execution (`runFullTrust` in MSIX) to run the local game binary and save local campaign files to your user profile directory.

## Optional In-App Purchases (Future Store Editions)
If optional store purchases are enabled in a future Google Play or Microsoft Store release, billing transactions are processed exclusively by Google Play Billing or Microsoft Store commerce under their respective privacy policies; Quorfee does not receive or store your payment credentials.

## Children's Privacy
Because Queen of the Nile collects no personal data and includes no online chat, user-generated content sharing, or third-party tracking, it is safe for players of all ages (intended rating: ESRB Everyone / PEGI 3).

## Contact
For privacy questions or support, please open an issue at:  
https://github.com/Quorfee/Queen/issues
