import 'package:flutter/widgets.dart';

/// Recoge [child] por arriba hasta ocuparle nada según [collapse] (0 = entero, 1 = recogido).
class ShrinkVertically extends StatelessWidget {
  final Animation<double> collapse;
  final Widget child;

  const ShrinkVertically({super.key, required this.collapse, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: collapse,
      child: child,
      builder: (context, child) => ClipRect(
        child: Align(alignment: Alignment.topCenter, heightFactor: 1 - collapse.value, child: child),
      ),
    );
  }
}
