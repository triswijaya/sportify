# Privacy policy

Sportify is a mobile app for finding sports partners, joining pickup games and training with an on-device form coach.
This page says what the app collects, why, who else handles it, and how to remove it.

Last updated: 2 December 2026.

## What the app collects

| Data | Why |
|---|---|
| Email address and password | To sign you in. The password is handled by the authentication service and is stored only as a hash. |
| Profile: username, display name, bio, the sports you play with your level, your goals | To show you to other people and to rank people who suit you. Other signed-in users can see these. |
| Swipes and matches | To make matches. Your choice on someone (like or pass) is private: nobody can read it, not even the other person. A match is visible to the two people in it. |
| Games you create or join | So others can see and join them. Other signed-in users can see a game and who joined it. |
| Messages in a match or a game | To deliver them. Only the people in that match or game can read them. |
| A push token and the platform (Android or iOS) of your phone | To send you notifications about new messages. |
| Error reports | To find and fix crashes (see "Who handles your data"). |

## What the app does not collect

- **Your location.** The app does not ask for it and does not store it.
- **Camera pictures.** The squat coach uses the camera, but the pose is worked out on your phone and the pictures are
  never saved or sent anywhere.
- **Advertising or tracking data.** There are no ads, no analytics service, and no data is sold or shared for
  marketing.

## Permissions

- **Camera**, only while the squat coach is open.
- **Notifications**, only if you allow them. The app works without them.
- **Internet**, to reach the server.

## Who handles your data

- **Supabase** hosts the database, sign-in and real-time messages. Your account data and messages are stored there.
- **Firebase Cloud Messaging (Google)** delivers push notifications. It receives your push token and each notification,
  which holds who wrote and the first part of the message.
- **Sentry** receives crash and error reports. They carry the app version and technical details of the error, not your
  IP address, name or email (the app switches this off), and no screenshots.

## How long data is kept, and how to remove it

Your data is kept while your account exists. **Profile, then Delete account** removes your account and everything that
belongs to it: your profile, swipes and matches, the conversations you were in, the games you created (with their chat
and the joins of other people), your messages in other games, and your push tokens. This cannot be undone. Because a
conversation or a game you created belongs to the people in it, they lose it too.

Error reports are kept by Sentry under its own retention rules and are not tied to your account.

## Children

Sportify is not meant for children under 13, and does not knowingly collect data from them.

## Changes

If this policy changes, the date above changes and this page is updated before the new version of the app is released.

## Contact

Questions or requests about your data: open an issue at <https://github.com/triswijaya/sportify/issues> or write to the
address on the author's GitHub profile.
