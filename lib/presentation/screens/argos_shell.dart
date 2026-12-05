import 'package:flutter/material.dart';

import '../app_services.dart';
import '../tabs/feed_tab.dart';
import '../tabs/history_tab.dart';
import '../tabs/settings_tab.dart';
import '../tabs/subscriptions_tab.dart';
import '../widgets/mini_player.dart';
import '../widgets/update_banner.dart';

/// Estructura principal: barra inferior con Inicio, Suscripciones, Historial y Ajustes. Las
/// pantallas de búsqueda, canal y video se abren encima.
class ArgosShell extends StatefulWidget {
  final AppServices services;

  const ArgosShell({super.key, required this.services});

  @override
  State<ArgosShell> createState() => _ArgosShellState();
}

class _ArgosShellState extends State<ArgosShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          FeedTab(services: services),
          SubscriptionsTab(services: services),
          HistoryTab(services: services),
          SettingsTab(services: services),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          UpdateBanner(updates: services.updates),
          MiniPlayer(services: services),
          NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (index) => setState(() => _index = index),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Inicio'),
              NavigationDestination(icon: Icon(Icons.subscriptions_outlined), selectedIcon: Icon(Icons.subscriptions_rounded), label: 'Suscripciones'),
              NavigationDestination(icon: Icon(Icons.history_rounded), label: 'Historial'),
              NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings_rounded), label: 'Ajustes'),
            ],
          ),
        ],
      ),
    );
  }
}
