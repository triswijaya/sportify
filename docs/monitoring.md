# Monitoring

Crashes and errors in the app are reported to Sentry. Nothing is reported unless a DSN is configured, so a
laptop build sends nothing anywhere.

## What is reported

- Unhandled Dart and Flutter errors, and native crashes on Android and iOS.
- Timings for one session in ten: start up, slow frames and frozen frames.
- The environment (`development` or `production`) and the app version, so an error can be tied to a release.

## What is not reported

- No IP address, no cookies, no user details (`sendDefaultPii` is off).
- No screenshots, so nothing people wrote ends up in an issue.
- The server side is not covered by Sentry. The Edge Functions log with `console.error`, and
  `supabase functions logs` shows them.

## Setting it up

1. Create a Sentry project for Flutter and copy its DSN.
2. Put it in the build settings you pass to Flutter. `env/dev.json` is not committed.

   ```json
   {
     "SUPABASE_URL": "http://127.0.0.1:54321",
     "SUPABASE_PUBLISHABLE_KEY": "...",
     "SENTRY_DSN": "https://<key>@<host>.ingest.sentry.io/<project>",
     "SENTRY_ENVIRONMENT": "development"
   }
   ```

3. In Sentry, add an alert rule for the project: when a new issue is created, send an email.

## Seeing an alert fire

Failures cannot be left to chance when the point is to prove the alert works, so cause one on purpose:

1. Run the app with the DSN set.
2. Temporarily make a button throw, for example in the Profile tab's Sign out handler:
   `throw StateError('monitoring test')`.
3. Tap it. The issue appears in Sentry within a minute, and the alert rule sends its email.
4. Remove the line.

## Limits

- Failures the app catches and shows as a message (a dropped connection, a refused request) are not reported.
- A slow query that still answers is invisible here; the load
  report (`docs/load-report.md`) is where those show up.
- With a tenth of sessions sampled, the timing figures are an estimate.
