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
}
