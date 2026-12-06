import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/models/comment.dart';

/// Un comentario: avatar, autor y cuándo lo escribió, el texto (se despliega al tocarlo si es
/// largo), los «me gusta» y cuántas respuestas tiene (solo el número).
class CommentTile extends StatefulWidget {
  /// Líneas que se enseñan antes de desplegar el texto.
  static const int collapsedLines = 5;

  final Comment comment;

  const CommentTile({super.key, required this.comment});

  @override
  State<CommentTile> createState() => _CommentTileState();
}

class _CommentTileState extends State<CommentTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final comment = widget.comment;
    final muted = theme.textTheme.bodySmall?.copyWith(color: AppTheme.muted);
    final meta = [comment.author, comment.publishedText].whereType<String>().join(' · ');
    return InkWell(
      onTap: () => setState(() => _expanded = !_expanded),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CommentAvatar(url: comment.avatarUrl, radius: 18),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Container(
                          padding: comment.isCreator
                              ? const EdgeInsets.symmetric(horizontal: 6, vertical: 1)
                              : EdgeInsets.zero,
                          decoration: comment.isCreator
                              ? BoxDecoration(color: AppTheme.surface, borderRadius: BorderRadius.circular(10))
                              : null,
                          child: Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    comment.text,
                    maxLines: _expanded ? null : CommentTile.collapsedLines,
                    overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.thumb_up_outlined, size: 15, color: AppTheme.muted),
                      if (comment.likesText != null) ...[
                        const SizedBox(width: 6),
                        Text(comment.likesText!, style: muted),
                      ],
                      if (comment.replyCountText != null) ...[
                        const SizedBox(width: 20),
                        Icon(Icons.chat_bubble_outline_rounded, size: 15, color: AppTheme.muted),
                        const SizedBox(width: 6),
                        Text(comment.replyCountText!, style: muted),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// La foto de quien comentó; un círculo con una persona mientras carga o si falla.
class CommentAvatar extends StatelessWidget {
  final String? url;
  final double radius;

  const CommentAvatar({super.key, required this.url, required this.radius});

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppTheme.surface,
      foregroundImage: url == null ? null : NetworkImage(url),
      onForegroundImageError: url == null ? null : (_, __) {},
      child: Icon(Icons.person_rounded, size: radius, color: AppTheme.muted),
    );
  }
}
