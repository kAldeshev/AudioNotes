import 'dart:convert';
import 'dart:typed_data';

import 'package:intl/intl.dart';

import '../../../tasks/data/models/project_model.dart';
import '../../../tasks/data/models/task_model.dart';
import '../../../tasks/domain/entities/project.dart';
import '../../../tasks/domain/entities/task.dart';

class ExportService {
  Uint8List toJson(List<Task> tasks, List<Project> projects) {
    final payload = {
      'exported_at': DateTime.now().millisecondsSinceEpoch,
      'version': '1',
      'projects':
          projects.map((p) => ProjectModel.fromEntity(p).toMap()).toList(),
      'tasks': tasks.map((t) => TaskModel.fromEntity(t).toMap()).toList(),
    };
    return Uint8List.fromList(utf8.encode(
      const JsonEncoder.withIndent('  ').convert(payload),
    ));
  }

  Uint8List toCsv(List<Task> tasks, List<Project> projects) {
    final projectNameById = {for (final p in projects) p.id: p.name};

    final buf = StringBuffer();
    buf.writeln(
      'ID,Title,Completed,Priority,Category,Project,Due Date,Created At',
    );

    for (final task in tasks) {
      buf.writeln([
        _csvEscape(task.id),
        _csvEscape(task.title),
        task.isCompleted ? 'Yes' : 'No',
        task.priority.name,
        task.category.name,
        _csvEscape(projectNameById[task.projectId] ?? task.projectId),
        task.dueDate != null
            ? DateFormat('yyyy-MM-dd').format(task.dueDate!)
            : '',
        DateFormat('yyyy-MM-dd').format(task.createdAt),
      ].join(','));
    }

    return Uint8List.fromList(utf8.encode('\uFEFF$buf'));
  }

  String _csvEscape(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
