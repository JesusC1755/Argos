import 'package:flutter/material.dart';

/// Fila de chips que se desplaza en horizontal: se elige uno de [options], marcado con [selected].
/// [useFeedStyle] aplica el estilo compartido de Inicio y Suscripciones.
class FilterChipBar<T> extends StatelessWidget {
  final List<T> options;
  final T selected;
  final String Function(T option) label;
  final ValueChanged<T> onSelected;
  final bool useFeedStyle;

  const FilterChipBar({
    super.key,
    required this.options,
    required this.selected,
    required this.label,
    required this.onSelected,
    this.useFeedStyle = false,
  });

  @override
  Widget build(BuildContext context) {
    final bar = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          for (final option in options)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 200),
                  child: Text(label(option), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                selected: selected == option,
                onSelected: (_) => onSelected(option),
              ),
            ),
        ],
      ),
    );
    if (!useFeedStyle) return bar;

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ChipTheme(
      data: ChipTheme.of(context).copyWith(
        backgroundColor: colors.surface,
        secondarySelectedColor: Color.alphaBlend(colors.primary.withValues(alpha: 0.20), colors.surface),
        labelStyle: theme.textTheme.labelMedium?.copyWith(color: colors.onSurface),
        checkmarkColor: colors.primary,
        side: BorderSide(color: colors.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      ),
      child: bar,
    );
  }
}
