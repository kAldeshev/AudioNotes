import 'package:audio_notes/features/tasks/presentation/widgets/edit_task_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';

void main() {
  late FakeTasks store;

  Future<void> open(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(390, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    store = FakeTasks();
    await tester.pumpWidget(await appHarness(
      store: store,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => EditTaskSheet.show(context),
            child: const Text('Open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    // The keyboard is up, as it is when the form opens on a phone.
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
  }

  testWidgets('Cancel and Done stay in place while the form scrolls',
      (tester) async {
    await open(tester);
    final done = tester.getCenter(find.text('Done'));
    final cancel = tester.getCenter(find.text('Cancel'));
    final title = find.byType(TextField).first;
    final before = tester.getTopLeft(title).dy;

    await tester.enterText(title, 'Buy milk');
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(title).dy, lessThan(before - 100));
    expect(tester.getCenter(find.text('Done')), done);
    expect(tester.getCenter(find.text('Cancel')), cancel);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byType(EditTaskSheet), findsNothing);
    expect(store.rows.values.single.title, 'Buy milk');
  });

  testWidgets('an empty title is reported inside the sheet', (tester) async {
    await open(tester);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byType(EditTaskSheet), findsOneWidget);
    expect(find.text('Title cannot be empty').hitTestable(), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(EditTaskSheet), findsNothing);
    expect(store.rows, isEmpty);
  });
}
