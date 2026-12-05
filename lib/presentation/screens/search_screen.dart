import 'package:flutter/material.dart';

import '../app_services.dart';
import '../widgets/search_field.dart';
import '../navigation.dart';

/// Búsqueda: campo de texto y el historial de búsquedas.
class SearchScreen extends StatefulWidget {
  final AppServices services;

  const SearchScreen({super.key, required this.services});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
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
    _services.searchHistory.add(text);
    openSearchResults(context, _services, text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Buscar')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SearchField(controller: _query, onSubmitted: _search, autofocus: true),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: _services.searchHistory,
              builder: (context, _) => _History(
                entries: _services.searchHistory.entries,
                onSelected: (entry) {
                  _query.text = entry;
                  _search(entry);
                },
                onRemoved: _services.searchHistory.remove,
                onCleared: _services.searchHistory.clear,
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
