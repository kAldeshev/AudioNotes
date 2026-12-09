enum ExportFormat {
  json('JSON', 'application/json', '.json'),
  csv('CSV', 'text/csv', '.csv');

  const ExportFormat(this.label, this.mimeType, this.extension);

  final String label;
  final String mimeType;
  final String extension;
}
