import 'package:audio_notes/features/calendar/presentation/screens/calendar_screen.dart';
import 'package:audio_notes/features/settings/presentation/screens/settings_screen.dart';
import 'package:audio_notes/features/tasks/domain/entities/task.dart';
import 'package:audio_notes/features/tasks/presentation/screens/tasks_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';

void main() {
  testWidgets('tabs switch sections and Back returns to the tasks',
      (tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(await appHarness(
      const TasksScreen(),
      tasks: [
        Task(
          id: '1',
          title: 'Buy milk',
          isCompleted: false,
          createdAt: DateTime(2026),
        ),
      ],
    ));
    await tester.pumpAndSettle();
    expect(find.text('Buy milk').hitTestable(), findsOneWidget);
    expect(find.byIcon(Icons.mic_rounded), findsOneWidget);

    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    expect(find.byType(CalendarScreen), findsOneWidget);
    expect(find.text('Buy milk').hitTestable(), findsNothing);
    expect(find.byIcon(Icons.mic_rounded), findsNothing);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsNothing);
    expect(find.text('Buy milk').hitTestable(), findsOneWidget);
    // The delayed check for the guided tour.
    await tester.pump(const Duration(seconds: 1));
  });
}
