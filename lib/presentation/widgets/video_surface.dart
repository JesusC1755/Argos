import 'package:flutter/material.dart';

import '../../infrastructure/native_player_engine.dart';
import '../controllers/player_controller.dart';
import 'video_tile.dart';

/// El video en curso, con la miniatura debajo mientras carga. Solo una vista a la vez recibe el
/// video: la última que se crea.
class VideoSurface extends StatelessWidget {
  final PlayerController player;
  final String? thumbnailUrl;
  final bool isPreparing;

  const VideoSurface({super.key, required this.player, required this.thumbnailUrl, required this.isPreparing});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      alignment: Alignment.center,
      children: [
        VideoThumbnail(url: thumbnailUrl),
        if (player.hasVideo) const IgnorePointer(child: AndroidView(viewType: NativePlayerEngine.viewType)),
        if (player.state.isBuffering || (isPreparing && !player.hasVideo)) const Center(child: CircularProgressIndicator()),
      ],
    );
  }
}
