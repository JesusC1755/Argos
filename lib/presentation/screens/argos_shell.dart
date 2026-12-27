import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../app_services.dart';
import '../navigation.dart';
import '../tabs/feed_tab.dart';
import '../tabs/history_tab.dart';
import '../tabs/settings_tab.dart';
import '../tabs/subscriptions_tab.dart';
import '../widgets/compact_nav_bar.dart';
import '../widgets/hide_on_scroll.dart';
import '../widgets/player_panel.dart';
import '../widgets/shrink_vertically.dart';
import '../widgets/update_banner.dart';

/// Estructura principal: barra inferior con Inicio, Suscripciones, Historial y Ajustes. Cada
/// pestaña lleva su propia pila de pantallas (búsqueda, resultados, canal), así que la barra y la
/// tarjeta del video siguen a la vista al navegar. El video es un panel sobre las pestañas: en
/// pantalla completa recoge la barra inferior y se arrastra hacia abajo para volver a la tarjeta.
class ArgosShell extends StatefulWidget {
  final AppServices services;

  const ArgosShell({super.key, required this.services});

  @override
  State<ArgosShell> createState() => _ArgosShellState();
}

class _ArgosShellState extends State<ArgosShell> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _feedRefreshDelay = Duration(seconds: 2);

  int _index = 0;
  final List<GlobalKey<NavigatorState>> _navigators = List.generate(4, (_) => GlobalKey<NavigatorState>());
  late final _tabObservers = List.generate(4, (_) => _ShowBarObserver(_barVisible, _scheduleFeedRefresh));
  Timer? _feedRefresh;
  bool _feedDataLoaded = false;

  /// La barra inferior se recoge al bajar por una lista y vuelve al subir o al cambiar de pantalla.
  final ValueNotifier<bool> _barVisible = ValueNotifier(true);

  /// Cuánto está ampliado el video: 0 es la tarjeta flotante y 1 la pantalla completa. Lo mueven el
  /// arrastre del panel y [_onNowPlayingChanged]; la barra inferior se recoge a la vez.
  late final AnimationController _expansion = AnimationController(vsync: this);
  bool _wasExpanded = false;

  NavigatorState get _current => _navigators[_index].currentState!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.services.nowPlaying.addListener(_onNowPlayingChanged);
    widget.services.feedDataReady.then((_) {
      if (!mounted) return;
      _feedDataLoaded = true;
      _scheduleFeedRefresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _scheduleFeedRefresh();

  bool get _canRefreshFeed =>
      _feedDataLoaded &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
      _index < 2 &&
      _navigators[_index].currentState?.canPop() == false &&
      !widget.services.nowPlaying.verificationPending &&
      !widget.services.nowPlaying.isExpanded;

  /// Da tiempo para elegir un video al volver. Cada cambio de pantalla vuelve a evaluar la carga.
  void _scheduleFeedRefresh() {
    _feedRefresh?.cancel();
    if (!_canRefreshFeed) return;
    _feedRefresh = Timer(_feedRefreshDelay, () {
      if (!_canRefreshFeed) return;
      final services = widget.services;
      if (services.nowPlaying.isPreparing || services.downloads.isAnalyzing || services.player.state.isBuffering) {
        _scheduleFeedRefresh();
        return;
      }
      unawaited(_index == 0 ? services.home.refreshIfStale() : services.feed.start());
    });
  }

  /// Al ampliar o recoger el video (desde un toque, Atrás o al cerrarlo) mueve el panel y avisa a
  /// la ventana flotante automática de si el video está en grande.
  void _onNowPlayingChanged() {
    final expanded = widget.services.nowPlaying.isExpanded;
    if (expanded != _wasExpanded) {
      _wasExpanded = expanded;
      widget.services.pip.setVideoOnScreen(expanded);
      _expansion.animateTo(expanded ? 1 : 0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
    _scheduleFeedRefresh();
  }

  /// Atrás: recoge el video si está en grande; si no, cierra la pantalla de la pestaña; si no hay, vuelve a Inicio; y desde Inicio sale de la app.
  void _onBack() {
    _barVisible.value = true;
    if (widget.services.fullscreen.isFullscreen) {
      widget.services.fullscreen.exit();
    } else if (widget.services.nowPlaying.isExpanded) {
      widget.services.nowPlaying.setExpanded(false);
    } else if (_current.canPop()) {
      _current.pop();
    } else if (_index != 0) {
      _onTabSelected(0);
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
      _scheduleFeedRefresh();
    }
  }

  Widget _tab(int index, Widget root) => Navigator(
        key: _navigators[index],
        observers: [_tabObservers[index]],
        onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => root),
      );

  @override
  void dispose() {
    _feedRefresh?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.services.nowPlaying.removeListener(_onNowPlayingChanged);
    _expansion.dispose();
    _barVisible.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
    // Con el teclado abierto (escribiendo una búsqueda) la barra estorba: se oculta.
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final systemInsets = MediaQuery.viewPaddingOf(context);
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
            if (!keyboardOpen)
              Positioned.fill(
                child: PlayerPanel(
                  services: services,
                  expansion: _expansion,
                  systemInsets: systemInsets,
                  onOpenChannel: (channelId) => openChannelOn(_current, services, channelId),
                ),
              ),
          ],
        ),
        bottomNavigationBar: keyboardOpen
            ? null
            : ShrinkVertically(
                collapse: _expansion,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    UpdateBanner(updates: services.updates),
                    HidingBar(
                      visible: _barVisible,
                      child: CompactNavBar(
                        selectedIndex: _index,
                        onSelected: _onTabSelected,
                        items: const [
                          CompactNavItem(icon: Icons.home_outlined, selectedIcon: Icons.home_rounded, label: 'Inicio'),
                          CompactNavItem(icon: Icons.subscriptions_outlined, selectedIcon: Icons.subscriptions_rounded, label: 'Suscripciones'),
                          CompactNavItem(icon: Icons.history_rounded, selectedIcon: Icons.history_rounded, label: 'Historial'),
                          CompactNavItem(icon: Icons.settings_outlined, selectedIcon: Icons.settings_rounded, label: 'Ajustes'),
                        ],
                      ),
                    ),
                    // Fondo oscuro fijo bajo los botones del sistema, también con la barra recogida:
                    // así no se ve el contenido a través de ellos y el cuerpo (con la tarjeta del video) acaba encima.
                    ColoredBox(color: AppTheme.surface, child: SizedBox(height: systemInsets.bottom, width: double.infinity)),
                  ],
                ),
              ),
      ),
    );
  }
}

/// Al cambiar de pantalla, muestra la barra y permite reevaluar la carga de novedades.
class _ShowBarObserver extends NavigatorObserver {
  final ValueNotifier<bool> _visible;
  final VoidCallback _onTopChanged;

  _ShowBarObserver(this._visible, this._onTopChanged);

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    _visible.value = true;
    _onTopChanged();
  }
}
