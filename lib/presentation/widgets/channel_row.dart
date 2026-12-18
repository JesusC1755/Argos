import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// El canal del video junto a los accesos para suscribirse, compartir y descargar. Tocar el avatar o el
/// nombre abre el canal. [subscribed] es null mientras no se sabe a qué canal pertenece el video:
/// el botón queda desactivado.
class ChannelRow extends StatelessWidget {
  final String name;
  final String? avatarUrl;
  final String? subscribersText;
  final bool? subscribed;
  final VoidCallback? onOpen;
  final VoidCallback? onToggleSubscription;
  final VoidCallback onShare;
  final VoidCallback? onDownload;
  final bool isDownloading;

  const ChannelRow({
    super.key,
    required this.name,
    this.avatarUrl,
    this.subscribersText,
    this.subscribed,
    this.onOpen,
    this.onToggleSubscription,
    required this.onShare,
    this.onDownload,
    this.isDownloading = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final avatarUrl = this.avatarUrl;
    final subscribersText = this.subscribersText;
    final channel = InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: AppTheme.surface,
            backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                if (subscribersText != null)
                  Text(subscribersText, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.muted)),
              ],
            ),
          ),
        ],
      ),
    );

    final label = subscribed == true ? 'Suscrito' : 'Suscribirse';
    final labelStyle = theme.textTheme.labelMedium;
    final subscribeStyle = FilledButton.styleFrom(
      minimumSize: const Size(48, 36),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      textStyle: labelStyle,
    );
    final actions = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        subscribed == true
            ? OutlinedButton(style: subscribeStyle, onPressed: onToggleSubscription, child: Text(label))
            : FilledButton(style: subscribeStyle, onPressed: onToggleSubscription, child: Text(label)),
        IconButton(
          tooltip: 'Compartir',
          icon: Transform.flip(flipX: true, child: const Icon(Icons.reply_outlined)),
          onPressed: onShare,
        ),
        IconButton(
          tooltip: isDownloading ? 'Descarga en curso' : 'Descargar',
          icon: Icon(isDownloading ? Icons.downloading_rounded : Icons.download_outlined),
          onPressed: isDownloading ? null : onDownload,
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 0),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final painter = TextPainter(
            text: TextSpan(text: label, style: labelStyle),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: 1,
          )..layout();
          // Deja sitio al canal, al botón con su relleno y a los dos iconos de 48 dp.
          final fitsInline = constraints.maxWidth >= 104 + 4 + painter.width + 20 + 96;
          painter.dispose();

          if (fitsInline) {
            return Row(children: [Expanded(child: channel), const SizedBox(width: 4), actions]);
          }
          return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [channel, actions]);
        },
      ),
    );
  }
}
