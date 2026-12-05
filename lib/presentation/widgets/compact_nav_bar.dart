import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Una pestaña de [CompactNavBar].
class CompactNavItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  const CompactNavItem({required this.icon, required this.selectedIcon, required this.label});
}

/// Barra inferior baja, como la de YouTube: icono y etiqueta, sin el óvalo de Material. La
/// pestaña elegida lleva el icono relleno y el color principal. No añade espacio para los botones
/// del sistema: eso lo pone quien la coloca.
class CompactNavBar extends StatelessWidget {
  static const double height = 50;

  final List<CompactNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const CompactNavBar({super.key, required this.items, required this.selectedIndex, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surface,
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++)
              Expanded(child: _Item(item: items[i], selected: i == selectedIndex, onTap: () => onSelected(i))),
          ],
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  final CompactNavItem item;
  final bool selected;
  final VoidCallback onTap;

  const _Item({required this.item, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = selected ? Theme.of(context).colorScheme.primary : AppTheme.muted;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? item.selectedIcon : item.icon, size: 24, color: color),
            const SizedBox(height: 2),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, height: 1.1, color: color, fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
            ),
          ],
        ),
      ),
    );
  }
}
