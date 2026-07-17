import 'package:equatable/equatable.dart';

class ImportPreview extends Equatable {
  const ImportPreview({
    required this.newTaskCount,
    required this.updatedTaskCount,
    required this.skippedTaskCount,
    required this.newProjectCount,
    required this.totalTasksInFile,
    required this.totalProjectsInFile,
    required this.hasSettings,
    required this.requiresPassword,
    this.filePath,
    this.warningMessage,
  });

  final int newTaskCount;
  final int updatedTaskCount;
  final int skippedTaskCount;
  final int newProjectCount;
  final int totalTasksInFile;
  final int totalProjectsInFile;
  final bool hasSettings;
  final bool requiresPassword;
  final String? filePath;
  final String? warningMessage;

  @override
  List<Object?> get props => [
        newTaskCount,
        updatedTaskCount,
        skippedTaskCount,
        newProjectCount,
        totalTasksInFile,
        totalProjectsInFile,
        hasSettings,
        requiresPassword,
        filePath,
        warningMessage,
      ];
}
