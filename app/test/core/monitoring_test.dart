import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/monitoring.dart';

void main() {
  test('without a DSN the app simply runs and monitoring is never started', () async {
    var ran = 0;
    var started = 0;
    await runWithMonitoring(
      dsn: '',
      run: () async => ran++,
      startMonitoring: (dsn, run) async => started++,
    );

    expect((ran, started), (1, 0));
  });

  test('a blank DSN counts as none', () async {
    var ran = 0;
    var started = 0;
    await runWithMonitoring(dsn: '   ', run: () async => ran++, startMonitoring: (dsn, run) async => started++);

    expect((ran, started), (1, 0));
  });

  test('with a DSN monitoring starts and runs the app inside it, so crashes are caught', () async {
    var ran = 0;
    String? seenDsn;
    await runWithMonitoring(
      dsn: ' https://key@example.ingest.sentry.io/1 ',
      run: () async => ran++,
      startMonitoring: (dsn, run) async {
        seenDsn = dsn;
        await run();
      },
    );

    expect(seenDsn, 'https://key@example.ingest.sentry.io/1');
    expect(ran, 1);
  });
}
