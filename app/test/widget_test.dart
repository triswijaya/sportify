import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/app.dart';

void main() {
  testWidgets('app opens on the home page', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: SportifyApp()));
    expect(find.text('Sportify'), findsOneWidget);
  });
}
