# Musica

Cross-platform **Android & iOS** music player powered by a companion **YouTube Music** backend, designed with a **Material 3 Expressive** (Android 16/17 inspired) aesthetic and layered **glass/blur effects**.

## Architecture

```
musica/
├── backend/   # FastAPI companion proxy (ytmusicapi + yt-dlp + HTTP Range audio proxy)
└── app/       # Flutter app (Android & iOS, Riverpod, just_audio, dynamic color, BackdropFilter blur)
```

- **Why a companion backend?** `ytmusicapi` handles structured YT Music search, home shelves, watch/radio queues, and synced/plain lyrics, while `yt-dlp` resolves audio-only streams behind an HTTP `Range`-enabled proxy (`/api/stream/{video_id}/proxy`) so both ExoPlayer (Android) and AVPlayer (iOS) can seek smoothly.
- **Local Library MVP:** Favorites, custom playlists, and recently played history are stored locally on device via `shared_preferences`.

## 1. Run the Companion Backend

```powershell
cd c:\Users\rushi\Desktop\musica\backend
py -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

Verify it is running: open `http://127.0.0.1:8000/api/health` in your browser.

## 2. Set Up & Run the Flutter App (Android Testing)

1. Install **Flutter SDK** and add `flutter\bin` to your `PATH` (Android Studio & Android SDK with OpenJDK 21 are already installed on this machine).
2. Generate the native `android/` and `ios/` platform runners inside `app/` (keeps all existing `lib/` code intact):
   ```powershell
   cd c:\Users\rushi\Desktop\musica\app
   flutter create . --platforms=android,ios
   flutter pub get
   ```
3. Run on an Android emulator or connected phone:
   ```powershell
   flutter run
   ```
   - **Android Emulator** defaults to `http://10.0.2.2:8000`.
   - **Physical Android/iOS device**: open **Settings** inside Musica and set your PC's LAN IP (e.g. `http://192.168.1.x:8000`).

### Native Platform Permissions (after `flutter create`)

- **Android** (`android/app/src/main/AndroidManifest.xml`):
  - Add `<uses-permission android:name="android.permission.INTERNET" />`
  - Add `<uses-permission android:name="android.permission.WAKE_LOCK" />`
  - Add `<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />`
  - Add `<uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK" />`
  - Allow local HTTP dev traffic with `android:usesCleartextTraffic="true"` on `<application>`.
- **iOS** (`ios/Runner/Info.plist`, build on macOS/Xcode):
  - Add `UIBackgroundModes` with `audio`.
  - Add `NSAppTransportSecurity` → `NSAllowsArbitraryLoads` for local dev backend testing.
