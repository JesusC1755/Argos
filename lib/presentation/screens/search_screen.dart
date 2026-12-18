import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../app_services.dart';
import '../controllers/search_suggestions_controller.dart';
import '../navigation.dart';
import '../widgets/search_field.dart';

/// Búsqueda: campo de texto con las opciones que aparecen al escribir y, con el campo vacío, el
/// historial de búsquedas. Con [returnsQuery] no abre los resultados: devuelve el texto elegido a
/// la pantalla que la abrió.
class SearchScreen extends StatefulWidget {
  final AppServices services;
  final String initialQuery;
  final bool returnsQuery;

  const SearchScreen({super.key, required this.services, this.initialQuery = '', this.returnsQuery = false});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final TextEditingController _query = TextEditingController(text: widget.initialQuery);
  late final SearchSuggestionsController _suggestions =
      SearchSuggestionsController(engine: _services.search, history: _services.searchHistory);

  AppServices get _services => widget.services;

  @override
  void initState() {
    super.initState();
    _query.addListener(() => _suggestions.onTextChanged(_query.text));
    _suggestions.onTextChanged(widget.initialQuery);
  }

  @override
  void dispose() {
    _query.dispose();
    _suggestions.dispose();
    super.dispose();
  }

  void _search(String query) {
    final text = query.trim();
    if (text.isEmpty) return;
    _services.searchHistory.add(text);
    if (widget.returnsQuery) {
      Navigator.of(context).pop(text);
    } else {
      openSearchResults(context, _services, text);
    }
  }

  /// Copia la opción al campo para seguir editándola, con el cursor al final.
  void _fill(String text) {
    _query.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsetsDirectional.only(end: 16),
          child: SearchField(controller: _query, onSubmitted: _search, autofocus: true),
        ),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([_suggestions, _services.searchHistory]),
        builder: (context, _) {
          if (_query.text.trim().isNotEmpty) {
            return _Suggestions(options: _suggestions.suggestions, onSelected: _search, onFill: _fill);
          }
          return _History(
            entries: _services.searchHistory.entries,
            onSelected: (entry) {
              _fill(entry);
              _search(entry);
            },
            onRemoved: _services.searchHistory.remove,
            onCleared: _services.searchHistory.clear,
          );
        },
      ),
    );
  }
}

/// Opciones al escribir: tocar una busca; la flecha la copia al campo para editarla.
class _Suggestions extends StatelessWidget {
  final List<SearchSuggestion> options;
  final ValueChanged<String> onSelected;
  final ValueChanged<String> onFill;

  const _Suggestions({required this.options, required this.onSelected, required this.onFill});

  @override
  Widget build(BuildContext context) {
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        for (final option in options)
          ListTile(
            leading: Icon(option.fromHistory ? Icons.history_rounded : Icons.search_rounded),
            title: Text(option.text, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: IconButton(
              tooltip: 'Usar en el campo',
              icon: const Icon(Icons.north_west_rounded),
              onPressed: () => onFill(option.text),
            ),
            onTap: () => onSelected(option.text),
          ),
      ],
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
            horizontalTitleGap: 12,
            minLeadingWidth: 20,
            leading: const Icon(Icons.history_rounded, color: AppTheme.muted, size: 20),
            title: Text(entry, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: IconButton(
              tooltip: 'Quitar búsqueda',
              icon: const Icon(Icons.close_rounded),
              iconSize: 18,
              color: AppTheme.muted,
              onPressed: () => onRemoved(entry),
            ),
            onTap: () => onSelected(entry),
          ),
      ],
    );
  }
}
