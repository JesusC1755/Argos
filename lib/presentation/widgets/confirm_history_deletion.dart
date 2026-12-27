import 'package:flutter/material.dart';

Future<bool> confirmHistoryDeletion(
  BuildContext context, {
  required String title,
  required String description,
  String actionLabel = 'Borrar',
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(description),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(actionLabel)),
      ],
    ),
  );
  return confirmed == true;
}
