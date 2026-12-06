import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// El título del video con sus vistas y fecha debajo. Si hay [onTap] (el video tiene descripción)
/// toda la zona se puede tocar y [stats] termina en «…más», como en YouTube.
class VideoTitleHeader extends StatelessWidget {
  final String title;
  final String? stats;
  final VoidCallback? onTap;

  const VideoTitleHeader({super.key, required this.title, this.stats, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stats = this.stats;
    final small = theme.textTheme.bodySmall?.copyWith(color: AppTheme.muted);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            if (stats != null && stats.isNotEmpty || onTap != null) ...[
              const SizedBox(height: 4),
              Text.rich(
                TextSpan(
                  style: small,
                  children: [
                    if (stats != null) TextSpan(text: stats),
                    if (onTap != null) TextSpan(text: '${stats == null || stats.isEmpty ? '' : '  '}…más', style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
