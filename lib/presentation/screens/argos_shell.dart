import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../app_services.dart';
import '../tabs/feed_tab.dart';
import '../tabs/history_tab.dart';
import '../tabs/settings_tab.dart';
import '../tabs/subscriptions_tab.dart';
import '../widgets/hide_on_scroll.dart';
import '../widgets/mini_player.dart';
import '../widgets/update_banner.dart';

/// Estructura principal: barra inferior con Inicio, Suscripciones, Historial y Ajustes. Cada
/// pestaña lleva su propia pila de pantallas (búsqueda, resultados, canal), así que la barra y el
/// mini-reproductor siguen a la vista al navegar. Solo el video se abre a pantalla completa.
class ArgosShell extends StatefulWidget {
  final AppServices services;

  const ArgosShell({super.key, required this.services});

  @override
  State<ArgosShell> createState() => _ArgosShellState();
}

class _ArgosShellState extends State<ArgosShell> {
  int _index = 0;
  final List<GlobalKey<NavigatorState>> _navigators = List.generate(4, (_) => GlobalKey<NavigatorState>());

  /// La barra inferior se recoge al bajar por una lista y vuelve al subir o al cambiar de pantalla.
  final ValueNotifier<bool> _barVisible = ValueNotifier(true);

  NavigatorState get _current => _navigators[_index].currentState!;

  /// Atrás: cierra la pantalla de la pestaña; si no hay, vuelve a Inicio; y desde Inicio sale de la app.
  void _onBack() {
    _barVisible.value = true;
    if (_current.canPop()) {
      _current.pop();
    } else if (_index != 0) {
      setState(() => _index = 0);
    } else {
      SystemNavigator.pop();
    }
  }

  void _onTabSelected(int index) {
    _barVisible.value = true;
    if (index == _index) {
      _current.popUntil((route) => route.isFirst);
    } else {
      setState(() => _index = index);
    }
  }

  Widget _tab(int index, Widget root) => Navigator(
        key: _navigators[index],
        observers: [_ShowBarObserver(_barVisible)],
        onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => root),
      );

  @override
  void dispose() {
    _barVisible.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
    // Con el teclado abierto (escribiendo una búsqueda) la barra estorba: se oculta.
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final systemInset = MediaQuery.viewPaddingOf(context).bottom;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        body: Stack(
          children: [
            HideOnScroll(
              visible: _barVisible,
              child: IndexedStack(
                index: _index,
                children: [
                  _tab(0, FeedTab(services: services)),
                  _tab(1, SubscriptionsTab(services: services)),
                  _tab(2, HistoryTab(services: services)),
                  _tab(3, SettingsTab(services: services)),
                ],
              ),
            ),
            // Flota sobre el contenido; con el teclado abierto taparía lo que se escribe.
            if (!keyboardOpen) Positioned.fill(child: MiniPlayer(services: services)),
          ],
        ),
        bottomNavigationBar: keyboardOpen
            ? null
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  UpdateBanner(updates: services.updates),
                  HidingBar(
                    visible: _barVisible,
                    // El hueco de los botones del sistema lo pinta la franja de abajo, no la barra.
                    child: MediaQuery.removePadding(
                      context: context,
                      removeBottom: true,
                      child: NavigationBar(
                        backgroundColor: AppTheme.surface,
                        selectedIndex: _index,
                        onDestinationSelected: _onTabSelected,
                        destinations: const [
                          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Inicio'),
                          NavigationDestination(icon: Icon(Icons.subscriptions_outlined), selectedIcon: Icon(Icons.subscriptions_rounded), label: 'Suscripciones'),
                          NavigationDestination(icon: Icon(Icons.history_rounded), label: 'Historial'),
                          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings_rounded), label: 'Ajustes'),
                        ],
                      ),
                    ),
                  ),
                  // Fondo oscuro fijo bajo los botones del sistema, también con la barra recogida:
                  // así no se ve el contenido a través de ellos y el cuerpo (con el mini-reproductor) acaba encima.
                  ColoredBox(color: AppTheme.surface, child: SizedBox(height: systemInset, width: double.infinity)),
                ],
              ),
      ),
    );
  }
}

/// Al abrir o cerrar una pantalla de la pestaña, la barra inferior vuelve a verse.
class _ShowBarObserver extends NavigatorObserver {
  final ValueNotifier<bool> _visible;

  _ShowBarObserver(this._visible);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _visible.value = true;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _visible.value = true;
}
