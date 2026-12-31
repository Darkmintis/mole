import 'package:material_ui/material_ui.dart';

/// Runs a storage change and reports failure instead of losing it.
Future<void> runStorageAction(
  BuildContext context,
  String failure,
  Future<void> Function() action,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
  } on Object catch (error) {
    messenger.showSnackBar(SnackBar(content: Text('$failure: $error')));
  }
}
