import '../../domain/entities/notion_entities.dart';
import '../../domain/entities/tracker_info.dart';
import '../../domain/services/task_snapshot.dart';

String plainText(Object? richText) => ((richText as List<dynamic>?) ?? const [])
    .map((t) => (t as Map<String, dynamic>)['plain_text'] as String? ?? '')
    .join();

/// Splits text into chunks of the size Notion accepts.
List<Map<String, dynamic>> richText(String text) {
  const limit = 2000;
  final chunks = <Map<String, dynamic>>[];
  for (var start = 0; start < text.length;) {
    var end = start + limit < text.length ? start + limit : text.length;
    // Keep surrogate pairs (emoji) together.
    if (end < text.length && (text.codeUnitAt(end - 1) & 0xFC00) == 0xD800) {
      end--;
    }
    chunks.add({
      'type': 'text',
      'text': {'content': text.substring(start, end)},
    });
    start = end;
  }
  return chunks;
}

/// Maps the columns of a Notion database to task fields by type and name.
/// Columns that are absent are simply not synchronised.
class NotionSchema {
  NotionSchema._({
    required this.titleName,
    required this.doneName,
    required this.doneIsStatus,
    required this.doneOptions,
    required this.dueName,
    required this.priorityName,
    required this.priorityOptions,
    required this.descriptionName,
    required this.assigneeName,
    required this.info,
  });

  factory NotionSchema.fromJson(Map<String, dynamic> properties) {
    Map<String, dynamic> prop(String name) =>
        properties[name] as Map<String, dynamic>;
    List<String> ofType(String type) =>
        properties.keys.where((n) => prop(n)['type'] == type).toList();
    String? named(List<String> names, Set<String> known) =>
        names.where((n) => known.contains(n.toLowerCase().trim())).firstOrNull;

    const doneNames = {
      'done',
      'completed',
      'complete',
      'готово',
      'выполнено',
    };
    const dueNames = {
      'due',
      'due date',
      'deadline',
      'date',
      'срок',
      'дедлайн',
      'дата',
    };

    final statuses = ofType('status');
    String? statusName =
        named(statuses, {'status', 'статус'}) ?? statuses.firstOrNull;
    final complete = <String>{};
    final trackerStatuses = <TrackerStatus>[];
    String? defaultStatus;
    if (statusName != null) {
      final status = prop(statusName)['status'] as Map<String, dynamic>;
      final byId = {
        for (final o in (status['options'] as List<dynamic>)
            .cast<Map<String, dynamic>>())
          o['id'] as String: o['name'] as String,
      };
      List<String> optionsOf(Map<String, dynamic> group) =>
          (group['option_ids'] as List<dynamic>)
              .map((id) => byId[id])
              .whereType<String>()
              .toList();
      // Groups are ordered To-do, In progress, Complete.
      final groups =
          (status['groups'] as List<dynamic>).cast<Map<String, dynamic>>();
      final completeGroup =
          groups.where((g) => g['name'] == 'Complete').firstOrNull ??
              groups.lastOrNull;
      if (completeGroup != null) complete.addAll(optionsOf(completeGroup));
      final todoOption = groups
          .where((g) => !identical(g, completeGroup))
          .expand(optionsOf)
          .firstOrNull;
      if (complete.isEmpty || todoOption == null) {
        statusName = null;
      } else {
        defaultStatus = todoOption;
        for (final name in groups.expand(optionsOf)) {
          trackerStatuses
              .add(TrackerStatus(name, isDone: complete.contains(name)));
        }
      }
    }

    final people = ofType('people');
    final assignee = named(people, {
          'assignee',
          'assigned to',
          'исполнитель',
          'ответственный',
        }) ??
        (people.length == 1 ? people.single : null);
    final dates = ofType('date');
    final priority = named(ofType('select'), {'priority', 'приоритет'});
    final options = <String, String>{};
    if (priority != null) {
      final select = prop(priority)['select'] as Map<String, dynamic>;
      for (final o in (select['options'] as List<dynamic>? ?? const [])) {
        final name = (o as Map<String, dynamic>)['name'] as String;
        final level = _priorityLevel(name);
        if (level != null) options.putIfAbsent(level, () => name);
      }
    }

    return NotionSchema._(
      titleName: ofType('title').first,
      doneName: statusName ?? named(ofType('checkbox'), doneNames),
      doneIsStatus: statusName != null,
      doneOptions: complete,
      dueName:
          named(dates, dueNames) ?? (dates.length == 1 ? dates.single : null),
      priorityName: priority,
      priorityOptions: options,
      descriptionName: named(ofType('rich_text'), {'description', 'описание'}),
      assigneeName: assignee,
      info: TrackerInfo(
        statuses: trackerStatuses,
        defaultStatus: defaultStatus,
        priorities: options,
        hasAssignee: assignee != null,
      ),
    );
  }

  final String titleName;
  final String? doneName;
  final bool doneIsStatus;
  final Set<String> doneOptions;
  final String? dueName;
  final String? priorityName;
  final Map<String, String> priorityOptions;
  final String? descriptionName;
  final String? assigneeName;
  final TrackerInfo info;

  static String? _priorityLevel(String name) =>
      switch (name.toLowerCase().trim()) {
        'low' || 'низкий' => 'low',
        'medium' || 'средний' => 'medium',
        'high' || 'высокий' => 'high',
        'none' || 'нет' => 'none',
        _ => null,
      };

  SyncSnapshot decode(Map<String, dynamic> properties) {
    Map<String, dynamic>? prop(String? name) =>
        name == null ? null : properties[name] as Map<String, dynamic>?;
    final result = <String, String?>{};

    final title = normalizeTitle(plainText(prop(titleName)?['title']));
    if (title.isNotEmpty) result[SyncField.title] = title;

    final done = prop(doneName);
    if (done != null) {
      if (doneIsStatus) {
        final status =
            (done['status'] as Map<String, dynamic>?)?['name'] as String?;
        if (status != null) result[SyncField.status] = status;
      } else {
        result[SyncField.done] = done['checkbox'] == true ? '1' : '0';
      }
    }

    final description = prop(descriptionName);
    if (description != null) {
      result[SyncField.description] =
          normalizeDescription(plainText(description['rich_text']));
    }

    final people = prop(assigneeName)?['people'] as List<dynamic>?;
    if (people != null) {
      result[SyncField.assignee] = encodeAssignees(
        people.map((p) => (p as Map<String, dynamic>)['id'] as String),
      );
    }

    final due = prop(dueName);
    if (due != null) {
      final start = (due['date'] as Map<String, dynamic>?)?['start'] as String?;
      result[SyncField.due] =
          start == null ? null : encodeDue(DateTime.parse(start));
    }

    final priority = prop(priorityName);
    if (priority != null) {
      final name =
          (priority['select'] as Map<String, dynamic>?)?['name'] as String?;
      final level = name == null ? 'none' : _priorityLevel(name);
      // Custom options such as "Urgent" have no equivalent: leave them alone.
      if (level != null) result[SyncField.priority] = level;
    }
    return result;
  }

  bool isDone(Map<String, dynamic> properties) {
    final done = properties[doneName] as Map<String, dynamic>?;
    if (done == null) return false;
    return doneIsStatus
        ? doneOptions
            .contains((done['status'] as Map<String, dynamic>?)?['name'])
        : done['checkbox'] == true;
  }

  Map<String, dynamic> encode(SyncSnapshot values) {
    final result = <String, dynamic>{};
    if (values.containsKey(SyncField.title)) {
      result[titleName] = {
        'title': [
          {
            'text': {'content': values[SyncField.title]},
          },
        ],
      };
    }
    if (doneName != null &&
        !doneIsStatus &&
        values.containsKey(SyncField.done)) {
      result[doneName!] = {'checkbox': values[SyncField.done] == '1'};
    }
    final status = values[SyncField.status];
    if (doneName != null && doneIsStatus && status != null) {
      result[doneName!] = {
        'status': {'name': status},
      };
    }
    if (descriptionName != null && values.containsKey(SyncField.description)) {
      result[descriptionName!] = {
        'rich_text': richText(values[SyncField.description] ?? ''),
      };
    }
    if (assigneeName != null && values.containsKey(SyncField.assignee)) {
      result[assigneeName!] = {
        'people': [
          for (final id in (values[SyncField.assignee] ?? '').split(','))
            if (id.isNotEmpty) {'id': id},
        ],
      };
    }
    if (dueName != null && values.containsKey(SyncField.due)) {
      final due = values[SyncField.due];
      result[dueName!] = {
        'date': due == null ? null : {'start': due},
      };
    }
    if (priorityName != null && values.containsKey(SyncField.priority)) {
      final level = values[SyncField.priority]!;
      result[priorityName!] = {
        'select': level == 'none'
            ? null
            : {
                'name': priorityOptions[level] ??
                    '${level[0].toUpperCase()}${level.substring(1)}',
              },
      };
    }
    return result;
  }
}
