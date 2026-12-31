import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/mole_store.dart';
import '../core/mole_value_coercion.dart';
import '../sources/mole_source.dart';
import 'mole_actions.dart';
import 'mole_shell.dart';
import 'mole_value_renderer.dart';

/// Single entry: shows key/value (masked when sensitive), with **Edit** and
/// **Delete** actions. Edits are raw-string for MVP (see plan §3, V2 for
/// type-aware edits).
class MoleDetailView extends StatefulWidget {
  const MoleDetailView({
    super.key,
    required this.store,
    required this.source,
    required this.entry,
  });

  final MoleStore store;
  final MoleSource source;
  final MoleDataEntry entry;

  @override
  State<MoleDetailView> createState() => _MoleDetailViewState();
}

class _MoleDetailViewState extends State<MoleDetailView> {
  late bool _revealed;

  @override
  void initState() {
    super.initState();
    _revealed = !widget.entry.isSensitive;
    widget.store.addListener(_onStore);
  }

  @override
  void dispose() {
    widget.store.removeListener(_onStore);
    super.dispose();
  }

  MoleDataEntry? get _currentEntry {
    for (final entry in widget.store.entriesOf(widget.source)) {
      if (entry.key == widget.entry.key) return entry;
    }
    return null;
  }

  bool _closed = false;

  void _onStore() {
    if (!mounted || _closed) return;
    if (_currentEntry != null) {
      setState(() {});
      return;
    }
    // The entry is gone: close this screen once, and only this screen.
    if (ModalRoute.of(context)?.isCurrent ?? false) {
      _closed = true;
      Navigator.of(context).pop();
    }
  }

  Future<void> _editValue(BuildContext context) async {
    final entry = _currentEntry ?? widget.entry;
    // A hidden value is never put into the text field.
    final hidden = entry.isSensitive && !_revealed;
    final initial = hidden ? '' : editableText(entry.value);
    final saved = await showDialog<String>(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) =>
          _EditDialog(initial: initial, hidden: hidden, existing: entry.value),
    );

    // Saving without a change must not rewrite the value.
    if (saved == null || saved == initial || !context.mounted) return;
    await runStorageAction(
      context,
      'Could not save',
      () => widget.store.setValue(widget.source, entry.key, saved),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final entry = _currentEntry ?? widget.entry;
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete?'),
        content: Text('Delete "${entry.key}"? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await runStorageAction(
        context,
        'Could not delete',
        () => widget.store.deleteValue(widget.source, entry.key),
      );
    }
  }

  Future<void> _copy(BuildContext context) async {
    final entry = _currentEntry ?? widget.entry;
    final messenger = ScaffoldMessenger.of(context);
    var message = 'Reveal the value to copy it';
    if (!entry.isSensitive || _revealed) {
      final value = entry.value;
      final text = isEditableValue(value) && (value is Map || value is List)
          ? editableText(value)
          : '$value';
      await Clipboard.setData(ClipboardData(text: '${entry.key} = $text'));
      message = 'Copied to clipboard';
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final entry = _currentEntry ?? widget.entry;

    return MoleShell(
      builder: (context) {
        final scheme = Theme.of(context).colorScheme;

        return Scaffold(
          appBar: AppBar(
            leading: MoleShell.leading(context),
            title: Text(entry.key),
            actions: [
              if (entry.isSensitive)
                IconButton(
                  tooltip: _revealed ? 'Hide value' : 'Reveal value',
                  isSelected: _revealed,
                  onPressed: () => setState(() => _revealed = !_revealed),
                  icon: Icon(
                    _revealed
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                ),
              IconButton(
                tooltip: 'Copy',
                onPressed: () => _copy(context),
                icon: const Icon(Icons.copy_rounded),
              ),
              if (MoleValueRenderer.canEdit(entry))
                IconButton(
                  tooltip: 'Edit',
                  onPressed: () => _editValue(context),
                  icon: const Icon(Icons.edit_outlined),
                ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              Text(
                'Key',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              SelectableText(
                entry.key,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              Text(
                'Value',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              SizedBox(height: entry.isSensitive ? 6 : 8),
              MoleValueRenderer(entry: entry, revealed: _revealed),
              if (entry.isSensitive && !MoleValueRenderer.canEdit(entry))
                const SizedBox(height: 8),
              if (entry.isSensitive)
                Text(
                  'Sensitive value - masked by default. Use the eye icon to reveal.',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              const SizedBox(height: 24),
              Row(
                children: [
                  if (MoleValueRenderer.canEdit(entry)) ...[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _editValue(context),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: scheme.error,
                        foregroundColor: scheme.onError,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () => _delete(context),
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('Delete'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Text editor that only closes once the input fits the stored type.
class _EditDialog extends StatefulWidget {
  const _EditDialog({
    required this.initial,
    required this.hidden,
    required this.existing,
  });

  final String initial;
  final bool hidden;
  final Object? existing;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final text = _controller.text;
    if (text != widget.initial) {
      try {
        coerceEditedValue(text, widget.existing);
      } on FormatException catch (error) {
        setState(() => _error = error.message);
        return;
      }
    }
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit value'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        obscureText: widget.hidden,
        maxLines: widget.hidden ? 1 : 6,
        minLines: 1,
        decoration: InputDecoration(
          hintText: 'Value',
          helperText: widget.hidden ? 'Empty keeps the current value' : null,
          errorText: _error,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
