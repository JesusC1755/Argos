import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/models/video_description.dart';
import 'expandable_sheet.dart';

/// La descripción completa del video en una hoja que se abre a tres cuartos de pantalla y se
/// arrastra hasta casi arriba: título, me gusta, vistas y fecha, hashtags y el texto con sus
/// enlaces. Lo que se toque (marca de tiempo, enlace, canal) cierra la hoja y llama al aviso que
/// corresponde.
Future<void> showDescriptionSheet(
  BuildContext context, {
  required String title,
  required VideoDescription description,
  required ValueChanged<Duration> onSeek,
  required ValueChanged<String> onOpenLink,
  required ValueChanged<String> onOpenChannel,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      /// Cierra la hoja y después hace lo pedido, para que no quede tapando el video ni el canal.
      void act(void Function() action) {
        Navigator.pop(sheetContext);
        action();
      }

      return ExpandableSheet(
        initialFraction: 0.75,
        maxFraction: 0.95,
        builder: (context, controller) => _DescriptionContent(
          controller: controller,
          title: title,
          description: description,
          onClose: () => Navigator.pop(sheetContext),
          onSpanTap: (span) => act(() {
            switch (span.kind) {
              case DescriptionSpanKind.timestamp:
                onSeek(span.time!);
              case DescriptionSpanKind.link:
                onOpenLink(span.url!);
              case DescriptionSpanKind.channel:
                onOpenChannel(span.channelId!);
              case DescriptionSpanKind.hashtag:
                break;
            }
          }),
        ),
      );
    },
  );
}

class _DescriptionContent extends StatelessWidget {
  final ScrollController controller;
  final String title;
  final VideoDescription description;
  final VoidCallback onClose;
  final ValueChanged<DescriptionSpan> onSpanTap;

  const _DescriptionContent({
    required this.controller,
    required this.title,
    required this.description,
    required this.onClose,
    required this.onSpanTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CustomScrollView(
      controller: controller,
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetHandle(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
                child: Row(
                  children: [
                    Expanded(child: Text('Descripción', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
                    IconButton(tooltip: 'Cerrar', icon: const Icon(Icons.close_rounded), onPressed: onClose),
                  ],
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              ),
              if (description.facts.isNotEmpty) _facts(context),
              if (description.hashtags.isNotEmpty) _hashtags(context),
            ],
          ),
        ),
        if (description.text.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + MediaQuery.paddingOf(context).bottom),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: AppTheme.surface, borderRadius: BorderRadius.circular(12)),
                child: _DescriptionText(description: description, onSpanTap: onSpanTap),
              ),
            ),
          ),
      ],
    );
  }

  Widget _facts(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (final fact in description.facts)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(color: AppTheme.surface, borderRadius: BorderRadius.circular(12)),
              child: Column(
                children: [
                  Text(fact.title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  Text(fact.caption, style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.muted)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _hashtags(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final hashtag in description.hashtags)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: AppTheme.surface, borderRadius: BorderRadius.circular(8)),
              child: Text(hashtag, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
            ),
        ],
      ),
    );
  }
}

/// El texto de la descripción con sus marcas de tiempo, enlaces y canales tocables.
class _DescriptionText extends StatefulWidget {
  final VideoDescription description;
  final ValueChanged<DescriptionSpan> onSpanTap;

  const _DescriptionText({required this.description, required this.onSpanTap});

  @override
  State<_DescriptionText> createState() => _DescriptionTextState();
}

class _DescriptionTextState extends State<_DescriptionText> {
  /// Un reconocedor de toques por cada parte tocable; hay que soltarlos al salir.
  late final List<TapGestureRecognizer?> _recognizers = [
    for (final span in widget.description.spans)
      span.kind == DescriptionSpanKind.hashtag ? null : (TapGestureRecognizer()..onTap = () => widget.onSpanTap(span)),
  ];

  @override
  void dispose() {
    for (final recognizer in _recognizers) {
      recognizer?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final linkStyle = TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.w600);
    final text = widget.description.text;
    final spans = widget.description.spans;

    final children = <InlineSpan>[];
    var cursor = 0;
    for (var i = 0; i < spans.length; i++) {
      final span = spans[i];
      if (span.start < cursor) continue;
      if (span.start > cursor) children.add(TextSpan(text: text.substring(cursor, span.start)));
      children.add(TextSpan(text: text.substring(span.start, span.end), style: linkStyle, recognizer: _recognizers[i]));
      cursor = span.end;
    }
    if (cursor < text.length) children.add(TextSpan(text: text.substring(cursor)));

    return Text.rich(TextSpan(style: theme.textTheme.bodyMedium, children: children));
  }
}
