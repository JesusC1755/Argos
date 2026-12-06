import 'package:flutter/material.dart';

/// Hoja inferior que se abre a [initialFraction] de la pantalla, se arrastra hacia arriba hasta
/// [maxFraction] y, arrastrada hasta abajo del todo, se cierra. [builder] dibuja el contenido con
/// el [ScrollController] que debe usar su lista para que el arrastre y el desplazamiento se coordinen.
class ExpandableSheet extends StatefulWidget {
  static const double defaultMaxFraction = 0.9;

  final double initialFraction;
  final double maxFraction;
  final Widget Function(BuildContext context, ScrollController controller) builder;

  const ExpandableSheet({
    super.key,
    required this.initialFraction,
    this.maxFraction = defaultMaxFraction,
    required this.builder,
  });

  @override
  State<ExpandableSheet> createState() => _ExpandableSheetState();
}

class _ExpandableSheetState extends State<ExpandableSheet> {
  bool _closing = false;

  bool _onExtentChanged(DraggableScrollableNotification notification) {
    if (notification.extent <= 0.01 && !_closing) {
      _closing = true;
      Navigator.pop(context);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.initialFraction.clamp(0.1, widget.maxFraction);
    return NotificationListener<DraggableScrollableNotification>(
      onNotification: _onExtentChanged,
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: initial,
        minChildSize: 0,
        maxChildSize: widget.maxFraction,
        snap: true,
        snapSizes: [initial],
        builder: (context, controller) => Material(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          clipBehavior: Clip.antiAlias,
          child: widget.builder(context, controller),
        ),
      ),
    );
  }
}

/// La barrita sobre el título que indica que la hoja se puede arrastrar.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 32,
        height: 4,
        margin: const EdgeInsets.only(top: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.outlineVariant,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}
