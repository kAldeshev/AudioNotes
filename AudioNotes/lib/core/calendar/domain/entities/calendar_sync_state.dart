enum CalendarSyncState {
  synced,
  pendingUpload,
  pendingDownload,
  conflict,
  error,
  noCalendarEvent;

  static CalendarSyncState fromString(String? s) {
    switch (s) {
      case 'synced':
        return CalendarSyncState.synced;
      case 'pendingUpload':
        return CalendarSyncState.pendingUpload;
      case 'pendingDownload':
        return CalendarSyncState.pendingDownload;
      case 'conflict':
        return CalendarSyncState.conflict;
      case 'error':
        return CalendarSyncState.error;
      default:
        return CalendarSyncState.noCalendarEvent;
    }
  }
}
