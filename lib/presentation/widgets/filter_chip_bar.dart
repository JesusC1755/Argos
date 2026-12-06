import 'package:flutter/material.dart';

/// Fila de chips que se desplaza en horizontal: se elige uno de [options], marcado con [selected].
/// Sirve para los filtros de Inicio, de Suscripciones y de los videos relacionados.
class FilterChipBar<T> extends StatelessWidget {
  final List<T> options;
  final T selected;
  final String Function(T option) label;
  final ValueChanged<T> onSelected;

  const FilterChipBar({
    super.key,
    required this.options,
    required this.selected,
    required this.label,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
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
  }
}
