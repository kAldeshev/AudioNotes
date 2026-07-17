import 'package:equatable/equatable.dart';

class BackupEntry extends Equatable {
  const BackupEntry({
    required this.fileId,
    required this.fileName,
    required this.createdAt,
    required this.sizeBytes,
  });

  final String fileId;
  final String fileName;
  final DateTime createdAt;
  final int sizeBytes;

  bool get isEncrypted => fileName.contains('.enc.');

  @override
  List<Object?> get props => [fileId, fileName, createdAt, sizeBytes];
}
