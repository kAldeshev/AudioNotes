import 'package:audio_notes/features/tasks/domain/entities/subtask.dart';
import 'package:audio_notes/features/tasks/domain/entities/task.dart';
import 'package:audio_notes/features/tasks/presentation/widgets/task_list_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('subtasks open and close by tapping the task', (tester) async {
    var toggled = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(children: [
          TaskListItem(
            task: Task(
              id: '1',
              title: 'Task',
              isCompleted: false,
              createdAt: DateTime(2026),
              subtasks: const [Subtask(id: 'a', title: 'Step')],
            ),
            onToggle: () => toggled++,
            onDelete: () {},
            onEdit: () {},
            onToggleSubtask: (_) {},
          ),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Step'), findsNothing);
    await tester.tap(find.text('Task'));
    await tester.pumpAndSettle();
    expect(find.text('Step'), findsOneWidget);
    await tester.tap(find.text('Task'));
    await tester.pumpAndSettle();
    expect(find.text('Step'), findsNothing);
    expect(toggled, 0);
  });

  testWidgets('a long press selects, then a tap anywhere does', (tester) async {
    var selected = 0;
    var toggled = 0;
    Widget app({required bool selecting}) => MaterialApp(
          home: Scaffold(
            body: ListView(children: [
              TaskListItem(
                task: Task(
                  id: '1',
                  title: 'Task',
                  isCompleted: false,
                  createdAt: DateTime(2026),
                  subtasks: const [Subtask(id: 'a', title: 'Step')],
                ),
                selecting: selecting,
                selected: selecting,
                onSelect: () => selected++,
                onToggle: () => toggled++,
                onDelete: () {},
                onEdit: () {},
                onToggleSubtask: (_) {},
              ),
            ]),
          ),
        );
    await tester.pumpWidget(app(selecting: false));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Task'));
    await tester.pumpAndSettle();
    expect(selected, 1);

    await tester.pumpWidget(app(selecting: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Task'));
    // The checkbox is inert while selecting.
    await tester.tapAt(
      tester.getTopLeft(find.byType(InkWell).first) + const Offset(24, 26),
    );
    await tester.pumpAndSettle();
    expect(selected, 3);
    expect(toggled, 0);
    expect(find.text('Step'), findsNothing);
  });
}
