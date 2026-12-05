import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../infrastructure/native_player_engine.dart';
import '../controllers/player_controller.dart';
import 'video_tile.dart';

/// El video en curso, con la miniatura debajo mientras carga. Solo una vista a la vez recibe el
/// video: la última que se crea. [keepScreenOn] evita que la pantalla se apague mientras se ve;
/// [compact] reduce el indicador de carga para las cajas pequeñas.
class VideoSurface extends StatelessWidget {
  final PlayerController player;
  final String? thumbnailUrl;
  final bool keepScreenOn;
  final bool compact;

  const VideoSurface({
    super.key,
    required this.player,
    required this.thumbnailUrl,
    this.keepScreenOn = true,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      alignment: Alignment.center,
      children: [
        VideoThumbnail(url: thumbnailUrl),
        if (player.hasVideo)
          IgnorePointer(
            child: AndroidView(
              viewType: NativePlayerEngine.viewType,
              creationParams: {'keepScreenOn': keepScreenOn},
              creationParamsCodec: const StandardMessageCodec(),
            ),
          ),
        if (player.state.isBuffering || !player.hasVideo)
          Center(
            child: compact
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const CircularProgressIndicator(),
          ),
      ],
    );
  }
}
