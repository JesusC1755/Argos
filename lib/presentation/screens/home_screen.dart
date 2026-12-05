import 'package:flutter/material.dart';

import '../app_services.dart';
import '../widgets/search_field.dart';
import 'search_results_screen.dart';

/// Inicio: campo de búsqueda y el historial de búsquedas.
class HomeScreen extends StatefulWidget {
  final AppServices services;

  const HomeScreen({super.key, required this.services});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _query = TextEditingController();

  AppServices get _services => widget.services;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _search(String query) {
    final text = query.trim();
    if (text.isEmpty) return;
    _services.history.add(text);
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => SearchResultsScreen(services: _services, query: text),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Argos')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SearchField(controller: _query, onSubmitted: _search),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: _services.history,
              builder: (context, _) => _History(
                entries: _services.history.entries,
                onSelected: (entry) {
                  _query.text = entry;
                  _search(entry);
                },
                onRemoved: _services.history.remove,
                onCleared: _services.history.clear,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _History extends StatelessWidget {
  final List<String> entries;
  final ValueChanged<String> onSelected;
  final ValueChanged<String> onRemoved;
  final VoidCallback onCleared;

  const _History({required this.entries, required this.onSelected, required this.onRemoved, required this.onCleared});

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return const Center(child: Text('Busca un video para empezar'));
    }
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
          child: Row(
            children: [
              Text('Recientes', style: Theme.of(context).textTheme.titleSmall),
              const Spacer(),
              TextButton(onPressed: onCleared, child: const Text('Borrar todo')),
            ],
          ),
        ),
        for (final entry in entries)
          ListTile(
            leading: const Icon(Icons.history_rounded),
            title: Text(entry, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => onRemoved(entry)),
            onTap: () => onSelected(entry),
          ),
      ],
    );
  }
}
