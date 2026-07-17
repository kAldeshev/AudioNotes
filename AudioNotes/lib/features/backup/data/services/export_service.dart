import 'dart:convert';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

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

    return Uint8List.fromList(utf8.encode(buf.toString()));
  }

  Future<Uint8List> toPdf(List<Task> tasks, List<Project> projects) async {
    final doc = pw.Document();
    final projectNameById = {for (final p in projects) p.id: p.name};
    final fmt = DateFormat('yyyy-MM-dd');
    final now = fmt.format(DateTime.now());

    final tasksByProject = <String, List<Task>>{};
    for (final t in tasks) {
      tasksByProject.putIfAbsent(t.projectId, () => []).add(t);
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.end,
          children: [
            pw.Text(
              'Generated $now — page ${context.pageNumber}/${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 9),
            ),
          ],
        ),
        build: (context) {
          final widgets = <pw.Widget>[];

          widgets.add(
            pw.Header(
              level: 0,
              child: pw.Text(
                'AudioNotes — Task Export',
                style: pw.TextStyle(
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
          );

          for (final projectId in tasksByProject.keys) {
            final projectName = projectNameById[projectId] ?? projectId;
            final projectTasks = tasksByProject[projectId]!;

            widgets.add(pw.SizedBox(height: 12));
            widgets.add(
              pw.Header(
                child: pw.Text(
                  projectName,
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            );

            widgets.add(
              pw.Table(
                border: pw.TableBorder.all(width: 0.5),
                columnWidths: {
                  0: const pw.FixedColumnWidth(20),
                  1: const pw.FlexColumnWidth(3),
                  2: const pw.FixedColumnWidth(60),
                  3: const pw.FixedColumnWidth(70),
                },
                children: [
                  pw.TableRow(
                    decoration:
                        const pw.BoxDecoration(color: PdfColors.grey300),
                    children: [
                      _tableHeader(''),
                      _tableHeader('Title'),
                      _tableHeader('Priority'),
                      _tableHeader('Due Date'),
                    ],
                  ),
                  ...projectTasks.map((task) {
                    return pw.TableRow(children: [
                      _tableCell(task.isCompleted ? '✓' : ''),
                      _tableCell(task.title),
                      _tableCell(task.priority.name),
                      _tableCell(
                        task.dueDate != null ? fmt.format(task.dueDate!) : '—',
                      ),
                    ]);
                  }),
                ],
              ),
            );
          }

          return widgets;
        },
      ),
    );

    return doc.save();
  }

  pw.Widget _tableHeader(String text) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: pw.Text(
          text,
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
        ),
      );

  pw.Widget _tableCell(String text) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: pw.Text(text, style: const pw.TextStyle(fontSize: 9)),
      );

  String _csvEscape(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
