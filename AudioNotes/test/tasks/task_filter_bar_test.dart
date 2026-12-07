import 'package:audio_notes/features/notion_sync/domain/entities/tracker_info.dart';
import 'package:audio_notes/features/tasks/domain/entities/priority.dart';
import 'package:audio_notes/features/tasks/presentation/state/tasks_state.dart';
import 'package:audio_notes/features/tasks/presentation/widgets/sort_filter_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a filter menu takes several values and stays open',
      (tester) async {
    var state = const TasksState();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => TaskFilterBar(
              state: state,
              info: TrackerInfo.local,
              onPriorityChanged: (p) =>
                  setState(() => state = state.copyWith(priorityFilter: p)),
              onStatusChanged: (_) {},
              onDueChanged: (d) =>
                  setState(() => state = state.copyWith(dueFilter: d)),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Due'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tomorrow'));
    await tester.pumpAndSettle();
    expect(state.dueFilter, {DueFilter.today, DueFilter.tomorrow});
    expect(find.text('Today +1'), findsOneWidget);

    // Unticking one keeps the other.
    await tester.tap(find.text('Today').last);
    await tester.pumpAndSettle();
    expect(state.dueFilter, {DueFilter.tomorrow});

    await tester.tap(find.text('Any due'));
    await tester.pumpAndSettle();
    expect(state.dueFilter, isEmpty);
    expect(find.text('Any due'), findsNothing);
    expect(state.priorityFilter, isEmpty);
    expect(TaskPriority.values, isNotEmpty);
  });
}
