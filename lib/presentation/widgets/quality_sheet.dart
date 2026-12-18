import 'package:flutter/material.dart';

import '../../domain/models/stream_option.dart';

/// Hoja inferior para elegir la calidad de reproducción.
Future<void> showQualitySheet(
  BuildContext context, {
  required List<StreamOption> options,
  required StreamOption? current,
  required ValueChanged<StreamOption> onSelected,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Calidad', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            for (final option in options)
              ListTile(
                title: Text(option.label),
                trailing: option == current ? Icon(Icons.check_rounded, color: Theme.of(sheetContext).colorScheme.primary) : null,
                onTap: () {
                  if (ModalRoute.of(sheetContext)?.isCurrent != true) return;
                  Navigator.pop(sheetContext);
                  onSelected(option);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
  );
}
