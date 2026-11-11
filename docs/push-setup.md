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

The code is in place: `FirebasePushService` (`app/lib/features/push/data/firebase_push_service.dart`) is
used when Firebase starts, and `NoopPushService` otherwise. The Google services Gradle plugin is applied
only when `app/android/app/google-services.json` exists, so a build without the file still works and
runs without notifications. What is left is the Firebase project itself:

1. In the Firebase console, create a project and add an Android app with the package name
   `com.tristantowijaya.sportify`.
2. Download `google-services.json` into `app/android/app/`. It is ignored by git, so it never enters the
   repository.
3. In Project settings, Service accounts, generate a new private key. This JSON file is the server's
   credential. Keep it out of the repository and out of the app.
4. Give the function the key.

   ```bash
   # a hosted project
   supabase secrets set FCM_SERVICE_ACCOUNT="$(cat service-account.json)"

   # local: a file that git ignores
   echo "FCM_SERVICE_ACCOUNT=$(python3 -c 'import json,sys; print(json.dumps(json.load(open("service-account.json"))))')" \
     > supabase/functions/.env.local
   supabase functions serve --env-file supabase/functions/.env.local
   ```

5. Run the app on an Android phone or an emulator with Google Play services, against the local stack.

   ```bash
   adb reverse tcp:54321 tcp:54321     # the phone reaches Supabase on this laptop
   cd app && flutter run -d <device> --dart-define-from-file=env/dev.json
   ```

   Sign in, then allow notifications when asked. A row appears in `device_tokens`.
6. Sign in as someone else on a second device (or the web preview), write in a game you share, and put
   the first app in the background. A notification arrives, and tapping it opens the chat.

Notifications reach an Android device or emulator with Google Play services. An iOS build needs an Apple
Developer account for APNs, which this project does not have, so iOS is not covered.

## Limits

- A device that cannot register when the app starts (offline) tries again the next time the app starts.
- The notification text is the sender and the first 120 characters of the message.
- There is no unread count and no way to mute a game yet.
- While the app is open, Android shows no banner: the chat on screen updates live instead.
- The token comes from `getToken()`, which `firebase_messaging` has deprecated in favour of an
  installation id. The function is written for the registration token, so the switch waits until the
  installation id is shown to work with it on a real device.
