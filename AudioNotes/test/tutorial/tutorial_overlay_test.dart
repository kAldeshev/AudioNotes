import 'package:audio_notes/features/tutorial/presentation/tutorial_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<bool?> run(WidgetTester tester, Future<void> Function() act) async {
    final a = GlobalKey();
    final b = GlobalKey();
    final missing = GlobalKey();
    bool? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Column(children: [
            Text('A', key: a),
            Text('B', key: b),
            TextButton(
              onPressed: () async => result = await showTutorial(context, [
                TutorialStep(target: a, title: 'First', text: 'one'),
                TutorialStep(target: missing, title: 'Gone', text: 'x'),
                TutorialStep(target: b, title: 'Second', text: 'two'),
              ]),
              child: const Text('Start'),
            ),
          ]),
        ),
      ),
    ));
    await tester.tap(find.text('Start'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await act();
    return result;
  }

  testWidgets('walks through the steps on screen and finishes', (t) async {
    final result = await run(t, () async {
      expect(find.text('First'), findsOneWidget);
      expect(find.text('1 / 2'), findsOneWidget);
      await t.tap(find.text('Next'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Gone'), findsNothing);
      expect(find.text('Second'), findsOneWidget);
      await t.tap(find.text('Got it'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
    });
    expect(result, isTrue);
    expect(find.text('Second'), findsNothing);
  });

  testWidgets('skipping reports that the tour was not finished', (t) async {
    final result = await run(t, () async {
      await t.tap(find.text('Skip tour'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
    });
    expect(result, isFalse);
  });
}
