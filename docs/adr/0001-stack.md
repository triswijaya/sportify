# ADR 0001: Flutter + Supabase

## Status
Accepted

## Context
Sportify is a mobile app for finding sports partners, organizing pickup
games, and training with an on-device AI form coach. It needs:

- Android and iOS from one codebase, with Android as the store release.
- Smooth gesture-driven UI (swipe cards) on mid-range devices.
- Offline support for the swipe deck and chat.
- Realtime chat and match notifications.
- On-device pose detection through the camera.
- Correct behavior under concurrency (two users matching at once,
  several users joining the last open slot).

## Decision

### Client
- Flutter (Dart) for Android and iOS. Android ships to the Play Store;
  iOS is built and tested on the simulator but not published.
- Riverpod for state management.
- Drift (SQLite) for local cache and the offline action queue.
- Feature-first structure: each feature owns its `ui/`, `state/`, `data/`.
  Widgets never call the network directly.

### Backend
- Supabase: Postgres (with PostGIS), Auth (JWT access and refresh tokens),
  Realtime, Storage.
- Business rules (matching, slot allocation, data access) live in SQL
  functions and Row Level Security, tested with pgTAP. The server is the
  source of truth; the client applies optimistic updates and reconciles.
- Endpoints that need privileged access (account deletion, push dispatch)
  are Supabase Edge Functions, called over HTTPS with the user's JWT.

### Delivery
- GitHub Actions for analysis, tests, and builds.
- Firebase Cloud Messaging for push notifications.
- Sentry for crash and error reporting.
- Build flavors for dev, staging, and production.

## Alternatives considered
- React Native: viable, but on-device pose detection relies more on
  third-party native modules.
- Custom backend (e.g. Laravel or Node): full control, but auth, realtime,
  and storage would be rebuilt from scratch for the same result.
- Native Swift and Kotlin: best platform fit, but two codebases.

## Consequences
- Depends on Supabase. Mitigated by keeping logic in portable Postgres SQL
  instead of vendor-specific features.
- The Supabase SDK hides most raw REST calls, so Edge Functions are where
  HTTP, token handling, and error mapping are written by hand.
