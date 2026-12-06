import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/models/share_target.dart';
import '../controllers/share_controller.dart';

/// Menú para compartir [link] con las apps como iconos redondos, como el de YouTube. Primero copiar
/// el enlace, luego las redes sociales y la mensajería, después el resto de apps que aceptan
/// texto y al final «Más», que abre el selector del sistema. Recogido enseña la primera fila;
/// arrastrándolo hacia arriba se ven todas, y hacia abajo se cierra.
Future<void> showShareSheet(
  BuildContext context, {
  required ShareController share,
  required String link,
  String? subject,
}) {
  final messenger = ScaffoldMessenger.of(context);

  Future<void> run(Future<void> Function() action, {String? done}) async {
    try {
      await action();
      if (done != null) messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('No se pudo compartir')));
    }
  }

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => _ShareSheet(
      share: share,
      link: link,
      subject: subject,
      onChosen: (action, {done}) {
        Navigator.pop(sheetContext);
        run(action, done: done);
      },
    ),
  );
}

class _ShareSheet extends StatefulWidget {
  /// Alto de la parte fija: asa, título y una fila de apps.
  static const double _collapsedHeight = 196;
  static const double _expandedFraction = 0.9;

  final ShareController share;
  final String link;
  final String? subject;
  final void Function(Future<void> Function() action, {String? done}) onChosen;

  const _ShareSheet({required this.share, required this.link, required this.subject, required this.onChosen});

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    // Ya hay una lista guardada que se ve al momento; esto la deja al día.
    widget.share.refresh();
  }

  /// Al arrastrar el menú hasta abajo del todo se cierra.
  bool _onExtentChanged(DraggableScrollableNotification notification) {
    if (notification.extent <= 0.01 && !_closing) {
      _closing = true;
      Navigator.pop(context);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context).height;
    final collapsed = ((_ShareSheet._collapsedHeight + MediaQuery.paddingOf(context).bottom) / screen).clamp(0.1, 0.9);
    final theme = Theme.of(context);
    return NotificationListener<DraggableScrollableNotification>(
      onNotification: _onExtentChanged,
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: collapsed,
        minChildSize: 0,
        maxChildSize: _ShareSheet._expandedFraction,
        snap: true,
        snapSizes: [collapsed],
        builder: (context, controller) => Material(
          color: theme.colorScheme.surfaceContainerLow,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          clipBehavior: Clip.antiAlias,
          child: ListenableBuilder(
            listenable: widget.share,
            builder: (context, _) => _content(context, controller, widget.share.targets),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, ScrollController controller, List<ShareTarget> targets) {
    final options = <Widget>[
      _Option(
        label: 'Copiar enlace',
        icon: const Icon(Icons.link_rounded),
        onTap: () => widget.onChosen(() => Clipboard.setData(ClipboardData(text: widget.link)), done: 'Enlace copiado'),
      ),
      for (final target in targets)
        _Option(
          label: target.label,
          icon: Image.memory(target.icon, fit: BoxFit.cover, gaplessPlayback: true),
          onTap: () => widget.onChosen(() => widget.share.shareTo(target, widget.link, subject: widget.subject)),
        ),
      _Option(
        label: 'Más',
        icon: const Icon(Icons.more_horiz_rounded),
        onTap: () => widget.onChosen(() => widget.share.shareText(widget.link, subject: widget.subject)),
      ),
    ];
    return CustomScrollView(
      controller: controller,
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 32,
                  height: 4,
                  margin: const EdgeInsets.only(top: 12),
                  decoration: BoxDecoration(color: Theme.of(context).colorScheme.outlineVariant, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Text('Compartir', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(8, 0, 8, 8 + MediaQuery.paddingOf(context).bottom),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 90, mainAxisExtent: 104),
            delegate: SliverChildListDelegate(options),
          ),
        ),
      ],
    );
  }
}

/// Un destino: círculo con su icono y el nombre debajo.
class _Option extends StatelessWidget {
  static const double _size = 56;

  final String label;
  final Widget icon;
  final VoidCallback onTap;

  const _Option({required this.label, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 40,
      child: Column(
        children: [
          ClipOval(
            child: SizedBox.square(
              dimension: _size,
              child: ColoredBox(color: Theme.of(context).colorScheme.surfaceContainerHighest, child: icon),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
