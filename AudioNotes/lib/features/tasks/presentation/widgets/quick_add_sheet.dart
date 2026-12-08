import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import 'voice_hints.dart';

/// One line of text that the AI turns into a whole task: date, reminder,
/// priority, project and subtasks, the same way as a dictated task.
class QuickAddSheet extends StatefulWidget {
  const QuickAddSheet({super.key, required this.onSubmit});

  final void Function(String text) onSubmit;

  @override
  State<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends State<QuickAddSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    widget.onSubmit(text);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('Add task in one line'), style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            ValueListenableBuilder(
              valueListenable: _controller,
              builder: (context, value, _) => TextField(
                controller: _controller,
                autofocus: true,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: 'Позвонить Анне завтра в 10, срочно',
                  suffixIcon: IconButton(
                    tooltip: tr('Add task'),
                    icon: const Icon(Icons.arrow_upward_rounded),
                    onPressed: value.text.trim().isEmpty ? null : _submit,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            VoiceHints(title: tr('What to write')),
          ],
        ),
      ),
    );
  }
}
