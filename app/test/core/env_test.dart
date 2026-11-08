import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/env.dart';

void main() {
  const key = 'sb_publishable_test';

  group('Env.check', () {
    test('rejects missing values', () {
      expect(
        () => Env.check(url: '', publishableKey: '', isRelease: false),
        throwsA(isA<StateError>().having((e) => e.message, 'message',
            allOf(contains('SUPABASE_URL'), contains('SUPABASE_PUBLISHABLE_KEY')))),
      );
    });

    test('rejects a malformed URL', () {
      expect(() => Env.check(url: 'not a url', publishableKey: key, isRelease: false), throwsStateError);
    });

    test('allows local http in development', () {
      Env.check(url: 'http://127.0.0.1:54321', publishableKey: key, isRelease: false);
    });

    test('rejects http in a release build', () {
      expect(() => Env.check(url: 'http://127.0.0.1:54321', publishableKey: key, isRelease: true), throwsStateError);
    });

    test('allows https in a release build', () {
      Env.check(url: 'https://abc.supabase.co', publishableKey: key, isRelease: true);
    });
  });
}
