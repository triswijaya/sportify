import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/responsive.dart';

void main() {
  test('window classes follow the Material breakpoints', () {
    expect(windowClassFor(320), WindowClass.compact);
    expect(windowClassFor(599.9), WindowClass.compact);
    expect(windowClassFor(600), WindowClass.medium);
    expect(windowClassFor(839.9), WindowClass.medium);
    expect(windowClassFor(840), WindowClass.expanded);
    expect(windowClassFor(1920), WindowClass.expanded);
  });

  test('columns fit as many tiles of the minimum width as the room allows, up to a cap', () {
    expect(columnsFor(320, minTile: 300), 1);
    expect(columnsFor(600, minTile: 280), 2);
    expect(columnsFor(900, minTile: 280), 3);
    expect(columnsFor(3000, minTile: 280), 4); // capped: wider than that is just margin
    expect(columnsFor(100, minTile: 280), 1); // never zero
  });

  test('big text asks for more room, but only up to a point', () {
    expect(scaledExtent(200, 1.0), 200);
    expect(scaledExtent(200, 1.5), 300);
    expect(scaledExtent(200, 3.0), 340); // capped at 1.7x so a card does not eat the screen
    expect(scaledExtent(200, 0.8), 200); // smaller text never shrinks a tap target
  });
}
