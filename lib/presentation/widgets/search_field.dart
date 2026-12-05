import 'package:flutter/material.dart';

/// Campo de búsqueda. Con [onTap] y sin [onSubmitted] es solo un acceso: no se escribe en él, al
/// tocarlo se abre la pantalla de búsqueda.
class SearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;
  final bool autofocus;

  const SearchField({super.key, required this.controller, this.onSubmitted, this.onTap, this.autofocus = false});

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      textInputAction: TextInputAction.search,
      onSubmitted: onSubmitted,
      readOnly: onTap != null,
      onTap: onTap,
      decoration: const InputDecoration(
        hintText: 'Buscar en YouTube',
        prefixIcon: Icon(Icons.search_rounded),
        contentPadding: EdgeInsets.symmetric(vertical: 12),
      ),
    );
  }
}
