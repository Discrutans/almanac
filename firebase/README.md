# Firebase for Almanac

One project for the app. Do not commit client secrets.

1. Create a Firebase project. Enable Auth (Google + Anonymous), Firestore, Storage, Cloud Messaging.
2. Cloud Functions need Blaze billing. Set a budget alert ($0–1). FCM delivery is free; family usage stays in the free Functions quota.
3. Add Android (`com.discrutans.almanac`), iOS, and a **Windows** app in the console.
4. Copy `google-services.json` to `android/app/` (gitignored).
5. Copy `GoogleService-Info.plist` to `ios/Runner/` (gitignored).
6. Optional: `flutterfire configure` writes gitignored `lib/firebase_options.dart`.
7. Windows (no C++ Firestore): copy `firebase/client.json.example` → `firebase/client.json` with the same `apiKey` + `projectId`. Create an OAuth **Desktop** client in Google Cloud and put its ID in `googleClientId`.
8. Spark: `firebase deploy --only firestore:rules,storage:rules` (no Blaze). If the CLI does not accept `storage:rules`, use `firestore:rules,storage`. Do **not** include `functions` unless closed-app FCM is in scope (Blaze). From `functions/`: `npm install` only when deploying Functions.
9. iOS: add the reversed Google client ID URL scheme (`REVERSED_CLIENT_ID`) from the plist to `CFBundleURLTypes`. Enable Push Notifications on the App ID.

Without those config files the app uses in-memory cloud (tests/CI). Live FCM to a closed app requires the deployed Functions.

## Spark vs premium

- Spark (free in the app): Auth, Firestore while the app is open, one owned cloud space (family **or** booking), three members unless the owner sets `rosterOpen`, calendar window ±2 months.
- Member and second-space caps are **client-only**. Firestore rules do not count collections.
- Premium / Blaze: closed-app FCM (`CloudFeature.usePush`), ±12 months (`widerHistory`), extra owned space, photo upload.

## Manual QA (Firebase booking)

- [ ] Owner creates a booking calendar without Play and opens **Услуга и окна записи** (service, 5/2 cycle, form fields).
- [ ] Guest joins by invite and books by tapping a grid slot (or **Записаться** on a day that has slots). Form fields are plain text; answers show on the owner overlay.
- [ ] Guest **+** does not open `/session`. Owner can cancel someone else’s booking.
- [ ] Family `membersViewOnly`: inbox/day swipe and event edit stay off.
- [ ] Fourth join is blocked in the UI until `rosterOpen`; rules do not enforce the cap.
- [ ] Without Play, a closed app does not get FCM.

Windows does not link Firebase C++ (`cloud_firestore` / `firebase_auth` / `firebase_core` / `firebase_storage`): the prebuilt libs fail LNK2001 (`_Avx2WmemEnabled`). CMake stubs stay. Runtime uses `RestSpaceCloud` (Auth REST + Firestore REST) against this same project. Owner sign-in on Windows is Google via loopback; others join by invite (anonymous Auth). Closed-app push stays on the phone (FCM). Windows uses local reminders.

Manual check after configs exist: create a shared calendar on the PC, send the invite link, open it on the phone; an event typed on the phone appears on the PC week grid.
