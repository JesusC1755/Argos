import 'package:flutter/material.dart';

/// Campo de búsqueda de las pantallas de inicio y de resultados.
class SearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onSubmitted;
  final bool autofocus;

  const SearchField({super.key, required this.controller, required this.onSubmitted, this.autofocus = false});

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      textInputAction: TextInputAction.search,
      onSubmitted: onSubmitted,
      decoration: const InputDecoration(
        hintText: 'Buscar en YouTube',
        prefixIcon: Icon(Icons.search_rounded),
        contentPadding: EdgeInsets.symmetric(vertical: 12),
      ),
    );
  }
}
