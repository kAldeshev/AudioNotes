class TrackerStatus {
  const TrackerStatus(this.name, {this.isDone = false});

  final String name;
  final bool isDone;
}

/// What a Notion database offers for task fields. Cached for use offline.
class TrackerInfo {
  const TrackerInfo({
    this.statuses = const [],
    this.defaultStatus,
    this.priorities = const {},
    this.people = const {},
    this.ownerId,
    this.hasAssignee = false,
  });

  factory TrackerInfo.fromJson(Map<String, dynamic> json) => TrackerInfo(
        statuses: (json['statuses'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .map((s) =>
                TrackerStatus(s['name'] as String, isDone: s['done'] as bool))
            .toList(),
        defaultStatus: json['defaultStatus'] as String?,
        priorities: (json['priorities'] as Map<String, dynamic>).cast(),
        people: (json['people'] as Map<String, dynamic>).cast(),
        ownerId: json['ownerId'] as String?,
        hasAssignee: json['hasAssignee'] as bool,
      );

  /// For projects that are not linked to Notion.
  static const local = TrackerInfo(
    statuses: [
      TrackerStatus('Not started'),
      TrackerStatus('In progress'),
      TrackerStatus('Done', isDone: true),
    ],
    defaultStatus: 'Not started',
  );

  final List<TrackerStatus> statuses;
  final String? defaultStatus;

  /// Priority level → option name in Notion.
  final Map<String, String> priorities;

  /// User id → name.
  final Map<String, String> people;
  final String? ownerId;
  final bool hasAssignee;

  /// Statuses to offer; databases with a plain checkbox have none.
  List<TrackerStatus> get choices =>
      statuses.isEmpty ? local.statuses : statuses;

  bool isDone(String? status) =>
      choices.any((s) => s.name == status && s.isDone);

  /// The status of a task. Completion wins over a stale status, and
  /// [fallback] fills in a status that was never chosen in the app.
  String? effectiveStatus(
    String? status, {
    required bool isCompleted,
    String? fallback,
  }) {
    bool fits(String? name) =>
        choices.any((s) => s.name == name && s.isDone == isCompleted);
    for (final name in [status, fallback, defaultStatus]) {
      if (fits(name)) return name;
    }
    return choices.where((s) => s.isDone == isCompleted).firstOrNull?.name;
  }

  TrackerInfo withPeople(Map<String, String> people, String? ownerId) =>
      TrackerInfo(
        statuses: statuses,
        defaultStatus: defaultStatus,
        priorities: priorities,
        people: people,
        ownerId: ownerId,
        hasAssignee: hasAssignee,
      );

  Map<String, dynamic> toJson() => {
        'statuses': [
          for (final s in statuses) {'name': s.name, 'done': s.isDone},
        ],
        'defaultStatus': defaultStatus,
        'priorities': priorities,
        'people': people,
        'ownerId': ownerId,
        'hasAssignee': hasAssignee,
      };
}
