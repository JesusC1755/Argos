import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../domain/models/media_info.dart';
import '../../domain/models/stream_option.dart';

/// Permite comparar las opciones de video y audio antes de confirmar una descarga.
Future<void> showDownloadSheet(
  BuildContext context, {
  required MediaInfo info,
  required ValueChanged<StreamOption> onSelected,
}) async {
  final option = await showModalBottomSheet<StreamOption>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _DownloadSheet(info: info),
  );
  if (option != null) onSelected(option);
}

String? _sizeOf(StreamOption option) =>
    Formatters.formatSize(option.filesize, approx: option.filesizeIsApprox)?.replaceFirst('.', ',');

class _DownloadSheet extends StatefulWidget {
  final MediaInfo info;

  const _DownloadSheet({required this.info});

  @override
  State<_DownloadSheet> createState() => _DownloadSheetState();
}

class _DownloadSheetState extends State<_DownloadSheet> {
  late StreamType _mode = widget.info.videoOptions.isEmpty ? StreamType.audioOnly : StreamType.video;
  late final Map<StreamType, StreamOption?> _selected = {
    StreamType.video: widget.info.videoOptions.firstOrNull,
    StreamType.audioOnly: widget.info.audioOptions.where((option) => option.extension == 'm4a').firstOrNull ??
        widget.info.audioOptions.firstOrNull,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isVideo = _mode == StreamType.video;
    final options = isVideo ? widget.info.videoOptions : widget.info.audioOptions;
    final selected = _selected[_mode];
    final size = selected == null ? null : _sizeOf(selected);
    final action = isVideo ? 'Descargar video' : 'Descargar audio';

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('Descargar', style: theme.textTheme.titleLarge)),
                      IconButton(
                        tooltip: 'Cerrar',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _modeSelector(theme.colorScheme),
                  const SizedBox(height: 12),
                  if (options.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text('No hay opciones de descarga', textAlign: TextAlign.center),
                    )
                  else
                    _optionsGrid(options, selected),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.download_rounded),
              label: Text(size == null ? action : '$action · $size', textAlign: TextAlign.center),
              onPressed: selected == null
                  ? null
                  : () {
                      if (ModalRoute.of(context)?.isCurrent == true) Navigator.of(context).pop(selected);
                    },
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeSelector(ColorScheme colors) {
    return SegmentedButton<StreamType>(
      expandedInsets: EdgeInsets.zero,
      showSelectedIcon: false,
      segments: [
        ButtonSegment(
          value: StreamType.video,
          label: const Text('Video'),
          icon: const Icon(Icons.videocam_rounded),
          enabled: widget.info.videoOptions.isNotEmpty,
        ),
        ButtonSegment(
          value: StreamType.audioOnly,
          label: const Text('Audio'),
          icon: const Icon(Icons.headphones_rounded),
          enabled: widget.info.audioOptions.isNotEmpty,
        ),
      ],
      selected: {_mode},
      onSelectionChanged: (modes) => setState(() => _mode = modes.single),
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? colors.primaryContainer : colors.surface,
        ),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
        side: WidgetStatePropertyAll(BorderSide(color: colors.outlineVariant)),
      ),
    );
  }

  Widget _optionsGrid(List<StreamOption> options, StreamOption? selected) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 8.0;
        final minTileWidth = 9 * MediaQuery.textScalerOf(context).scale(14);
        final width = constraints.maxWidth;
        final tileWidth = width >= 2 * minTileWidth + gap ? (width - gap) / 2 : width;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final option in options)
              SizedBox(
                width: tileWidth,
                child: _DownloadOption(
                  option: option,
                  selected: option == selected,
                  onTap: () => setState(() => _selected[_mode] = option),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _DownloadOption extends StatelessWidget {
  final StreamOption option;
  final bool selected;
  final VoidCallback onTap;

  const _DownloadOption({required this.option, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final height = option.height;
    final label = !option.isAudioOnly && height != null && height > 0 ? '${height}p' : option.label;
    final details = [option.note, _sizeOf(option)].whereType<String>().join(' · ');

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? Color.alphaBlend(colors.primary.withValues(alpha: 0.17), colors.surface) : AppTheme.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? colors.primary : colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  if (details.isNotEmpty)
                    Text(details, style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.muted)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
