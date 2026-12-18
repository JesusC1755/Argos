import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/models/channel_info.dart';

/// Fila horizontal con el avatar y el nombre de cada canal suscrito. Un punto azul marca los que
/// tienen videos nuevos y el canal elegido se resalta. A la derecha queda fijo «Canales», como un
/// avatar más con su icono, y la fila se difumina en ese borde para avisar de que hay más canales.
class ChannelStrip extends StatelessWidget {
  /// Ancho del difuminado del borde derecho de la fila.
  static const double _fade = 24;

  final List<ChannelInfo> channels;
  final String? selectedId;
  final bool Function(String channelId) hasNew;
  final ValueChanged<ChannelInfo> onSelected;
  final VoidCallback onShowAll;

  const ChannelStrip({
    super.key,
    required this.channels,
    required this.selectedId,
    required this.hasNew,
    required this.onSelected,
    required this.onShowAll,
  });

  @override
  Widget build(BuildContext context) {
    final labelStyle = Theme.of(context).textTheme.bodySmall;
    final fontSize = MediaQuery.textScalerOf(context).scale(labelStyle?.fontSize ?? 12);
    final labelHeight = fontSize * (labelStyle?.height ?? 1.4);
    return SizedBox(
      height: 80 + labelHeight.ceilToDouble(),
      child: Row(
        children: [
          Expanded(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) => LinearGradient(
                colors: const [Colors.white, Colors.white, Colors.transparent],
                stops: [0, 1 - _fade / bounds.width, 1],
              ).createShader(bounds),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(left: 8, right: _fade),
                itemCount: channels.length,
                itemBuilder: (context, index) {
                  final channel = channels[index];
                  return _ChannelAvatar(
                    channel: channel,
                    selected: channel.id == selectedId,
                    hasNew: hasNew(channel.id),
                    onTap: () => onSelected(channel),
                  );
                },
              ),
            ),
          ),
          _ShowAll(onTap: onShowAll),
        ],
      ),
    );
  }
}

class _ChannelAvatar extends StatelessWidget {
  static const double _radius = 28;

  final ChannelInfo channel;
  final bool selected;
  final bool hasNew;
  final VoidCallback onTap;

  const _ChannelAvatar({required this.channel, required this.selected, required this.hasNew, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final avatarUrl = channel.avatarUrl;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 80,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: selected ? scheme.primary : Colors.transparent, width: 2),
                  ),
                  child: CircleAvatar(
                    radius: _radius,
                    backgroundColor: AppTheme.surface,
                    backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl),
                  ),
                ),
                if (hasNew)
                  Positioned(
                    right: 2,
                    bottom: 2,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: scheme.secondary,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppTheme.background, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              channel.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: selected ? scheme.primary : null,
                    fontWeight: selected ? FontWeight.w600 : null,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

/// El acceso a la lista completa: un círculo como los avatares, con su icono y su nombre debajo.
class _ShowAll extends StatelessWidget {
  final VoidCallback onTap;

  const _ShowAll({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 72,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Mismo hueco que el avatar (borde de 2 + espacio de 2), para que queden alineados.
            Padding(
              padding: const EdgeInsets.all(4),
              child: CircleAvatar(
                radius: _ChannelAvatar._radius,
                backgroundColor: AppTheme.surface,
                child: Icon(Icons.apps_rounded, color: scheme.primary),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Canales',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.primary, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
