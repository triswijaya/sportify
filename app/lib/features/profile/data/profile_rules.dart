// The same limits as the database (supabase/migrations/..._profiles.sql), so the
// user is told before a request is sent. The database stays the authority.

final _usernamePattern = RegExp(r'^[a-z0-9_]{3,30}$');

/// [username] must already be trimmed and lowercase.
String? usernameError(String username) =>
    _usernamePattern.hasMatch(username) ? null : 'Username must be 3 to 30 letters, digits or underscores.';

/// [name] must already be trimmed.
String? displayNameError(String name) =>
    name.isEmpty || name.length > 30 ? 'Enter a display name of up to 30 characters.' : null;

/// [bio] must already be trimmed. An empty bio is allowed (it is sent as null).
String? bioError(String bio) => bio.length > 150 ? 'Bio can be at most 150 characters.' : null;
