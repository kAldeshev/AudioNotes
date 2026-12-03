import '../entities/notion_entities.dart';

class MergeResult {
  const MergeResult({
    required this.toPush,
    required this.toPull,
    required this.merged,
  });

  final SyncSnapshot toPush;
  final SyncSnapshot toPull;
  final SyncSnapshot merged;
}

/// Field-level three-way merge, so edits to different fields never collide.
MergeResult mergeSnapshots({
  required SyncSnapshot base,
  required SyncSnapshot local,
  required SyncSnapshot remote,
  required bool remoteWinsConflicts,
}) {
  final toPush = <String, String?>{};
  final toPull = <String, String?>{};
  final merged = {...base};

  for (final key in remote.keys) {
    final l = local[key];
    final r = remote[key];
    if (l != r) {
      final localUnchanged = base.containsKey(key) && base[key] == l;
      final remoteUnchanged = base.containsKey(key) && base[key] == r;
      // Never chosen in the app, or a field the app did not have before:
      // emptiness must not erase the value in Notion.
      final localUnset = !local.containsKey(key) ||
          (!base.containsKey(key) && (l == null || l.isEmpty));
      if (localUnset ||
          localUnchanged ||
          (!remoteUnchanged && remoteWinsConflicts)) {
        toPull[key] = r;
      } else {
        toPush[key] = l;
      }
    }
    merged[key] = toPull.containsKey(key) ? r : l;
  }
  return MergeResult(toPush: toPush, toPull: toPull, merged: merged);
}
