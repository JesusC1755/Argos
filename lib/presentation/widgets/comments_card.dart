import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/models/comment.dart';
import 'comment_tile.dart';

/// La tarjeta de comentarios bajo el video: el título con el contador y, debajo, el primer
/// comentario. Tocarla abre la lista completa. Mientras llega el primero solo muestra el título.
class CommentsCard extends StatelessWidget {
  final String? countText;
  final Comment? first;
  final VoidCallback onTap;

  const CommentsCard({super.key, required this.countText, required this.first, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final first = this.first;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Material(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Comentarios', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    if (countText != null) ...[
                      const SizedBox(width: 8),
                      Text(countText!, style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.muted)),
                    ],
                    const Spacer(),
                    const Icon(Icons.unfold_more_rounded, size: 20, color: AppTheme.muted),
                  ],
                ),
                if (first != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      CommentAvatar(url: first.avatarUrl, radius: 12),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text(first.text,
                              maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium)),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
