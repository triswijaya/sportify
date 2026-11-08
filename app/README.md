# Sportify app

Flutter client for Android (store release) and iOS (simulator only).
Architecture and stack: [ADR 0001](../docs/adr/0001-stack.md).

## Run locally

1. Start the backend from the repo root (needs Docker running):

   ```bash
   supabase start
   ```

2. Create your build config once:

   ```bash
   cp env/example.json env/dev.json
   ```

   Put the `PUBLISHABLE_KEY` from `supabase status` into `env/dev.json`.
   Files in `env/` are git-ignored except `example.json`.

3. Run the app:
   - **VS Code:** pick a device in the status bar, press F5
     ("Sportify (dev, local Supabase)").
   - **Terminal:** `flutter run --dart-define-from-file=env/dev.json`

   Without a config file the app stops at startup with a message saying
   what is missing.

### Devices
- **iOS simulator:** reaches the Mac's `127.0.0.1` directly. In Xcode 27 the
  simulator window is DeviceHub
  (`/Applications/Xcode.app/Contents/Applications/DeviceHub.app`).
- **Android emulator:** `127.0.0.1` is the emulator itself. Forward the
  Supabase port to the Mac once per emulator boot:

  ```bash
  adb reverse tcp:54321 tcp:54321
  ```

## Structure

```
lib/
├── main.dart          # validate config, start Supabase, runApp
├── app.dart           # MaterialApp
├── core/              # app-wide plumbing: env config, Supabase client
└── features/<name>/   # one folder per feature
    ├── ui/            # widgets only; never call the network
    ├── state/         # Riverpod providers and notifiers
    └── data/          # repositories: the only code that talks to Supabase
```

Repositories read the client from `supabaseClientProvider`, never from
`Supabase.instance`, so tests can override it.

## Gotchas
- **`.order()` sorts descending by default** in the Supabase Dart client,
  unlike SQL. Always pass `ascending:` explicitly:
  `.order('sort_order', ascending: true)`.
- **Release builds need `https`.** `Env` refuses an `http` URL in release
  mode so a store build can never point at a laptop.

## Checks

```bash
flutter analyze
flutter test
```

Database rules are tested separately from the repo root with
`supabase test db`.
