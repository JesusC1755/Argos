import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Campo de búsqueda. Con [onTap] y sin [onSubmitted] es solo un acceso: no se escribe en él, al
/// tocarlo se abre la pantalla de búsqueda. Con texto escrito enseña una X que lo borra, o que hace
/// [onClear] si se da (el acceso no puede borrar: la pantalla de búsqueda se abre vacía).
class SearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;
  final VoidCallback? onClear;
  final bool autofocus;
  final String hintText;

  const SearchField({
    super.key,
    required this.controller,
    this.onSubmitted,
    this.onTap,
    this.onClear,
    this.autofocus = false,
    this.hintText = 'Buscar',
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        autofocus: autofocus,
        textInputAction: TextInputAction.search,
        onSubmitted: onSubmitted,
        readOnly: onTap != null,
        onTap: onTap,
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: const TextStyle(color: AppTheme.muted),
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(tooltip: 'Borrar', icon: const Icon(Icons.close_rounded), onPressed: onClear ?? controller.clear),
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }
}
