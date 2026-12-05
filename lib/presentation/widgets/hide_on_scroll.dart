import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Escucha el desplazamiento vertical de [child] y lo refleja en [visible]: al bajar por una lista
/// pide ocultar la barra, y al subir o llegar arriba pide mostrarla. Se combina con [HidingBar].
class HideOnScroll extends StatelessWidget {
  final ValueNotifier<bool> visible;
  final Widget child;

  const HideOnScroll({super.key, required this.visible, required this.child});

  bool _onScroll(UserScrollNotification notification) {
    final metrics = notification.metrics;
    if (notification.depth != 0 || metrics.axis != Axis.vertical) return false;
    if (metrics.pixels <= metrics.minScrollExtent) {
      visible.value = true;
    } else if (notification.direction == ScrollDirection.reverse) {
      visible.value = false;
    } else if (notification.direction == ScrollDirection.forward) {
      visible.value = true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<UserScrollNotification>(onNotification: _onScroll, child: child);
}

/// Muestra [child] o lo recoge hacia abajo con una animación, según [visible].
class HidingBar extends StatelessWidget {
  final ValueListenable<bool> visible;
  final Widget child;

  const HidingBar({super.key, required this.visible, required this.child});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: visible,
      child: child,
      builder: (context, shown, child) => ClipRect(
        child: AnimatedAlign(
          alignment: Alignment.topCenter,
          heightFactor: shown ? 1 : 0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          child: child,
        ),
      ),
    );
  }
}
