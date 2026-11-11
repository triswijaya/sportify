# Push notifications

People get a notification when someone writes in a game they are in, or sends them a message.

## How it works

1. The app registers its Firebase Cloud Messaging (FCM) token with `register_device_token()` while
   someone is signed in, and removes it with `unregister_device_token()` when they sign out. A phone
   handed to another account moves to that account, and each person keeps at most 10 devices.
2. After a message is stored, the sender's app calls the `send-push` Edge Function with the message id.
3. The function checks that the caller wrote the message, finds the other people who can read it, and
   sends one notification to each of their devices through the FCM HTTP v1 API. A message is pushed
   once however often the function is asked (`push_log`). A token FCM no longer knows is deleted.
4. Tapping a notification opens the chat it was about.

The message is already safe on the server before any of this happens, so a notification that does not go
out never makes a message look unsent.

## What runs without Firebase

Everything except the delivery itself. Without a Firebase project the app uses `NoopPushService`: no
permission is asked, no token exists, nothing is registered. The function answers
`{"sent": 0, "configured": false}` when `FCM_SERVICE_ACCOUNT` is not set.

The database tests, the function tests and the integration script all run without Firebase:

```bash
supabase test db
deno test supabase/functions/
supabase/tests/functions/send_push.sh   # a fake Google stands in for FCM
```

## Connecting a Firebase project (Android)

1. In the Firebase console, create a project and add an Android app with the package name
   `com.tristantowijaya.sportify`.
2. Download `google-services.json` into `app/android/app/`. It is ignored by git, so it never enters the
   repository.
3. In Project settings, Service accounts, generate a new private key. This JSON file is the server's
   credential. Keep it out of the repository and out of the app.
4. Give the function the key:

   ```bash
   # a hosted project
   supabase secrets set FCM_SERVICE_ACCOUNT="$(cat service-account.json)"

   # local, in a file that is not committed
   supabase functions serve --env-file path/to/local.env
   ```

5. Replace `NoopPushService` with an implementation backed by `firebase_messaging` (add `firebase_core`
   and `firebase_messaging`, apply the Google services Gradle plugin, and override `pushServiceProvider`).
   The rest of the app only knows the `PushService` interface in
   `app/lib/features/push/data/push_service.dart`.

Notifications reach an Android device or emulator with Google Play services. An iOS build needs an Apple
Developer account for APNs, which this project does not have, so iOS is not covered.

## Limits

- A device that cannot register when the app starts (offline) tries again the next time the app starts.
- The notification text is the sender and the first 120 characters of the message.
- There is no unread count and no way to mute a game yet.
