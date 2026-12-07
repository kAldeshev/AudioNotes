import 'package:audio_notes/core/design/motion.dart';
import 'package:audio_notes/core/design/swipe_to_delete.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<({List<String> log})> pump(
    WidgetTester tester, {
    bool confirm = true,
    bool enabled = true,
  }) async {
    final log = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: SwipeToDelete(
                enabled: enabled,
                confirm: () async {
                  log.add('confirm');
                  return confirm;
                },
                onDeleted: () => log.add('deleted'),
                child: const SizedBox(height: 60, child: Text('card')),
              ),
            ),
          ),
        ),
      ),
    );
    return (log: log);
  }

  double cardX(WidgetTester tester) => tester.getTopLeft(find.text('card')).dx;

  testWidgets('a long swipe left asks, then deletes', (tester) async {
    final r = await pump(tester);
    final start = cardX(tester);
    await tester.drag(find.text('card'), const Offset(-220, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(r.log, ['confirm', 'deleted']);
    expect(cardX(tester), lessThan(start - 250));
    // Here the list never removes the card, as when deleting fails: it
    // comes back.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(cardX(tester), closeTo(start, 0.5));
  });

  testWidgets('a short swipe springs back without asking', (tester) async {
    final r = await pump(tester);
    final start = cardX(tester);
    await tester.timedDrag(
      find.text('card'),
      const Offset(-60, 0),
      const Duration(milliseconds: 600),
    );
    await tester.pumpAndSettle();
    expect(r.log, isEmpty);
    expect(cardX(tester), closeTo(start, 0.5));
  });

  testWidgets('a refused delete brings the card back', (tester) async {
    final r = await pump(tester, confirm: false);
    final start = cardX(tester);
    await tester.drag(find.text('card'), const Offset(-220, 0));
    await tester.pumpAndSettle();
    expect(r.log, ['confirm']);
    expect(cardX(tester), closeTo(start, 0.5));
  });

  testWidgets('pulling right only stretches a little', (tester) async {
    await pump(tester);
    final start = cardX(tester);
    final gesture =
        await tester.startGesture(tester.getCenter(find.text('card')));
    await gesture.moveBy(const Offset(20, 0));
    await gesture.moveBy(const Offset(200, 0));
    await tester.pump();
    final moved = cardX(tester) - start;
    expect(moved, greaterThan(0));
    expect(moved, lessThan(120));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(cardX(tester), closeTo(start, 0.5));
  });

  testWidgets('disabled while selecting', (tester) async {
    final r = await pump(tester, enabled: false);
    final start = cardX(tester);
    await tester.drag(find.text('card'), const Offset(-220, 0));
    await tester.pumpAndSettle();
    expect(r.log, isEmpty);
    expect(cardX(tester), start);
  });

  test('spring curve and projection', () {
    expect(AppMotion.curve.transform(0), 0);
    expect(AppMotion.curve.transform(1), 1);
    expect(AppMotion.curve.transform(0.5), greaterThan(0.9));
    expect(AppMotion.project(1000), closeTo(99, 0.5));
    expect(AppMotion.rubberBand(200, 300).abs(), lessThan(200));
  });
}
