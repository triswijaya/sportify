import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/snack.dart';

void main() {
  Future<Rect> shown(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) =>
                TextButton(onPressed: () => showNotice(context, 'Hello there'), child: const Text('go')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    // The bar itself is the material inside; the SnackBar widget also holds the margin.
    return tester.getRect(find.descendant(of: find.byType(SnackBar), matching: find.byType(Material)).first);
  }

  testWidgets('on a phone it spans the width with a small margin', (tester) async {
    final rect = await shown(tester, 400);
    expect(rect.left, 20);
    expect(rect.right, 380);
  });

  testWidgets('on a tablet it stays 520 wide and centred', (tester) async {
    final rect = await shown(tester, 1200);
    expect(rect.width, 520);
    expect(rect.center.dx, 600);
  });
}
