import 'package:flutter/material.dart';

/// "Deleted — Undo". [onUndo] puts the exact row back; if that fails (e.g.
/// its workout was deleted meanwhile) the user is told instead of a crash.
void showUndoSnackBar(
  ScaffoldMessengerState messenger,
  String message,
  Future<void> Function() onUndo,
) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            try {
              await onUndo();
            } catch (_) {
              messenger.showSnackBar(
                const SnackBar(content: Text('Couldn\'t undo that')),
              );
            }
          },
        ),
      ),
    );
}
