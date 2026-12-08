import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../tasks/domain/entities/project.dart';
import '../../../tasks/presentation/providers/providers.dart';
import '../../domain/entities/notion_entities.dart';
import '../providers/notion_providers.dart';

class NotionSettingsSection extends ConsumerWidget {
  const NotionSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notionSyncProvider);
    final notifier = ref.read(notionSyncProvider.notifier);

    if (!state.isConnected) {
      return ListTile(
        leading: const Icon(Icons.sync_alt_rounded),
        title: Text(tr('Connect Notion')),
        subtitle: Text(tr('Two-way sync, one database per project')),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => showDialog<void>(
          context: context,
          builder: (_) => const _ConnectDialog(),
        ),
      );
    }

    final projects =
        ref.watch(projectsProvider).projects.where((p) => !p.isShared).toList();
    final lastSync = state.lastSyncedAt;
    return Column(
      children: [
        if (state.isSyncing) const LinearProgressIndicator(minHeight: 2),
        ListTile(
          leading: const Icon(Icons.sync_alt_rounded),
          title: Text(tr('Notion connected')),
          subtitle: Text(
            state.errorMessage ??
                (lastSync == null
                    ? tr('Choose a database for each project')
                    : tr('Synced at {0}',
                        {'0': DateFormat.Hm().format(lastSync)})),
            style: state.errorMessage == null
                ? null
                : TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          trailing: IconButton(
            tooltip: tr('Sync now'),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: state.isSyncing ? null : () => notifier.sync(full: true),
          ),
        ),
        for (final project in projects)
          ListTile(
            leading: const Icon(Icons.folder_outlined),
            title: Text(project.name),
            subtitle:
                Text(state.databases[project.id]?.title ?? tr('Not synced')),
            trailing: const Icon(Icons.chevron_right_rounded),
            enabled: !state.isSyncing,
            onTap: () => showDialog<void>(
              context: context,
              builder: (_) => _DatabaseDialog(project: project),
            ),
          ),
        ListTile(
          leading: const Icon(Icons.link_off_rounded),
          title: Text(tr('Disconnect Notion')),
          subtitle: Text(tr('Tasks stay in both places')),
          onTap: notifier.disconnect,
        ),
      ],
    );
  }
}

class _DatabaseDialog extends ConsumerStatefulWidget {
  const _DatabaseDialog({required this.project});

  final Project project;

  @override
  ConsumerState<_DatabaseDialog> createState() => _DatabaseDialogState();
}

class _DatabaseDialogState extends ConsumerState<_DatabaseDialog> {
  late final Future<List<NotionDataSource>> _databases =
      ref.read(notionSyncProvider.notifier).listDatabases();

  void _select(NotionDataSource? database) {
    Navigator.pop(context);
    unawaited(ref
        .read(notionSyncProvider.notifier)
        .setDatabase(widget.project.id, database)
        .catchError((_) {}));
  }

  @override
  Widget build(BuildContext context) {
    final linked = ref.watch(notionSyncProvider).databases;
    final names = {
      for (final p in ref.watch(projectsProvider).projects) p.id: p.name,
    };
    final current = linked[widget.project.id];

    return AlertDialog(
      title: Text(tr('Database for «{0}»', {'0': widget.project.name})),
      content: SizedBox(
        width: double.maxFinite,
        child: FutureBuilder<List<NotionDataSource>>(
          future: _databases,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              final error = snapshot.error;
              return Text(error is NotionException
                  ? error.message
                  : tr('Could not load databases.'));
            }
            final databases = snapshot.data;
            if (databases == null) {
              return const SizedBox(
                height: 80,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            return ListView(
              shrinkWrap: true,
              children: [
                if (databases.isEmpty)
                  Text(
                    tr('No databases found. In Notion open the database → ••• → '
                        'Connections and add your integration.'),
                  ),
                for (final db in databases)
                  Builder(builder: (_) {
                    final owner = linked.entries
                        .where((e) =>
                            e.value == db &&
                            e.key != widget.project.id &&
                            names.containsKey(e.key))
                        .firstOrNull;
                    return ListTile(
                      title: Text(db.title),
                      subtitle: owner == null
                          ? null
                          : Text(tr(
                              'Used by «{0}». Its synced '
                              'tasks will move here.',
                              {'0': names[owner.key]})),
                      trailing: db == current
                          ? const Icon(Icons.check_rounded)
                          : null,
                      onTap: () => _select(db),
                    );
                  }),
                if (current != null)
                  ListTile(
                    title: Text(tr('Do not sync')),
                    onTap: () => _select(null),
                  ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('Cancel')),
        ),
      ],
    );
  }
}

class _ConnectDialog extends ConsumerStatefulWidget {
  const _ConnectDialog();

  @override
  ConsumerState<_ConnectDialog> createState() => _ConnectDialogState();
}

class _ConnectDialogState extends ConsumerState<_ConnectDialog> {
  final _controller = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final token = _controller.text.trim();
    if (token.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(notionSyncProvider.notifier).connect(token);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is NotionException
            ? e.message
            : tr('Could not connect to Notion.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(tr('Connect Notion')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '1. Create an internal integration at '
              'notion.so/my-integrations.\n'
              '2. Add it to each task database under Connections.\n'
              '3. Paste its secret here, then choose a database for each '
              'project.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              enabled: !_loading,
              decoration: InputDecoration(
                labelText: tr('Integration secret'),
                border: const OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('Cancel')),
        ),
        FilledButton(
          onPressed: _loading ? null : _connect,
          child: Text(_loading ? tr('Connecting…') : tr('Connect')),
        ),
      ],
    );
  }
}
