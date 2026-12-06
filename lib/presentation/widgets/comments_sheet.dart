import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../controllers/comments_controller.dart';
import 'comment_tile.dart';
import 'expandable_sheet.dart';

/// Todos los comentarios del video en una hoja que se abre a tres cuartos de pantalla y se arrastra
/// hasta casi arriba; carga más al llegar al final. Las respuestas solo muestran su cantidad.
Future<void> showCommentsSheet(BuildContext context, CommentsController comments) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => ExpandableSheet(
      initialFraction: 0.75,
      maxFraction: 0.95,
      builder: (context, controller) => _CommentsContent(
        comments: comments,
        scroll: controller,
        onClose: () => Navigator.pop(sheetContext),
      ),
    ),
  );
}

class _CommentsContent extends StatefulWidget {
  final CommentsController comments;
  final ScrollController scroll;
  final VoidCallback onClose;

  const _CommentsContent({required this.comments, required this.scroll, required this.onClose});

  @override
  State<_CommentsContent> createState() => _CommentsContentState();
}

class _CommentsContentState extends State<_CommentsContent> {
  /// Se piden más comentarios al quedar menos que esto por recorrer.
  static const double _loadMoreDistance = 600;

  CommentsController get _comments => widget.comments;

  @override
  void initState() {
    super.initState();
    widget.scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    widget.scroll.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    if (widget.scroll.position.extentAfter < _loadMoreDistance) _comments.loadMore();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _comments,
      builder: (context, _) {
        final items = _comments.comments;
        return CustomScrollView(
          controller: widget.scroll,
          slivers: [
            SliverToBoxAdapter(child: _header(context)),
            if (items.isEmpty) SliverToBoxAdapter(child: _emptyMessage()),
            SliverList.builder(
                itemCount: items.length, itemBuilder: (context, index) => CommentTile(comment: items[index])),
            SliverToBoxAdapter(child: _footer()),
            SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom)),
          ],
        );
      },
    );
  }

  Widget _header(BuildContext context) {
    final theme = Theme.of(context);
    final count = _comments.countText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SheetHandle(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
          child: Row(
            children: [
              Text('Comentarios', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              if (count != null) ...[
                const SizedBox(width: 10),
                Text(count, style: theme.textTheme.titleSmall?.copyWith(color: AppTheme.muted)),
              ],
              const Spacer(),
              IconButton(tooltip: 'Cerrar', icon: const Icon(Icons.close_rounded), onPressed: widget.onClose),
            ],
          ),
        ),
        const Divider(height: 1),
      ],
    );
  }

  Widget _emptyMessage() {
    if (_comments.isLoading) {
      return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
    }
    final error = _comments.error;
    if (error == null) {
      return const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No hay comentarios')));
    }
    return _errorBlock(error, _comments.retry);
  }

  Widget _footer() {
    if (_comments.isLoadingMore) {
      return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
    }
    final error = _comments.error;
    if (error == null || _comments.comments.isEmpty) return const SizedBox(height: 16);
    return _errorBlock(error, _comments.loadMore);
  }

  Widget _errorBlock(String error, VoidCallback onRetry) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text(error, textAlign: TextAlign.center),
          TextButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
    );
  }
}
