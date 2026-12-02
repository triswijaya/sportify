# Releasing the Android app

How a release build is signed and made, and what has to exist before one can go to the Play Store. Android is the
platform that ships; iOS is built and tried in the simulator only (see [ADR 0001](adr/0001-stack.md)).

## What is in place

- `app/android/app/build.gradle.kts` signs the release build with an **upload key** when `app/android/key.properties`
  exists, and with the debug key when it does not. So a fresh checkout and CI still build (the `android-build` job), and
  the result is not uploadable by mistake.
- `.gitignore` keeps `key.properties`, `*.jks` and `*.keystore` out of the repository.
- Checked on 14 Nov 2026: a release APK built with a throwaway key carried that key's certificate
  (`apksigner verify --print-certs`), and the build without `key.properties` still configured.

## One-time: make the upload key

Run this yourself and choose the passwords; they are not written anywhere in this repository. Keep the file outside the
project folder.

```bash
keytool -genkeypair -v -keystore ~/keys/sportify-upload.jks -alias upload \
  -keyalg RSA -keysize 2048 -validity 10000
```

Then create `app/android/key.properties` (ignored by git):

```properties
storeFile=/Users/you/keys/sportify-upload.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

Back the keystore up somewhere safe. Play can reset a lost upload key through its support process, but that takes time
and is not something to plan on.

## Build

Release builds read their server from a file that is not in the repository, like the development one
(`app/env/example.json` shows the keys):

```bash
cd app
flutter build appbundle --release --dart-define-from-file=env/prod.json
```

`prod.json` holds the production `SUPABASE_URL`, the **publishable** key (never the service key), `SENTRY_DSN` and
`SENTRY_ENVIRONMENT=production`. The result is `build/app/outputs/bundle/release/app-release.aab`.

Every upload needs a higher build number: the number after `+` in `version:` in `app/pubspec.yaml`
(`1.0.0+1` becomes `1.0.0+2`). The part before it is the version people see.

## Size

A release APK for every CPU type at once is 118 MB, of which the native libraries are 28 MB (armeabi-v7a), 34 MB
(arm64-v8a) and 37 MB (x86_64). The pose model is most of that. Play delivers one CPU type per phone from the app
bundle, so a phone downloads far less than the APK suggests. The size of the bundle and of a real download has not been
measured yet.

## Before the first upload

None of this exists yet.

- [ ] A production Supabase project, with the migrations applied (`supabase db push`), email confirmation switched on,
      and the Edge Function secrets set (see [push setup](push-setup.md)).
- [ ] A Firebase project and `google-services.json` for push. Without it the app builds and runs, with no
      notifications.
- [ ] A privacy policy at a public address. The app handles an email address, profile details and messages, and uses the
      camera (the picture stays on the phone, see [security](security.md)). A draft is in
      [privacy-policy.md](privacy-policy.md). It must be read against the app once more before it is submitted, and
      the address Play is given is its URL on GitHub once the repository is public.
- [ ] The Play Console forms: the data safety form, content rating, and the store listing with screenshots.
- [ ] The testing the Play Console asks of a new personal account before production. The rule in force when this was
      written was a closed test with 12 testers for 14 days; check it again before counting on it.
- [ ] The upload key above, and one install of the signed bundle on a real phone through an internal test track.

## Not done here

- Signing and uploading from CI. A key that can publish an app does not belong in a workflow of a portfolio project;
  the build is made on a laptop.
- iOS release. It needs a paid Apple developer account, which this project does not have.
