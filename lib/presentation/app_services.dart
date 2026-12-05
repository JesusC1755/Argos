import '../domain/ports/media_engine_port.dart';
import '../domain/ports/player_engine_port.dart';
import '../domain/ports/search_engine_port.dart';
import '../infrastructure/native_media_engine.dart';
import '../infrastructure/native_player_engine.dart';
import '../infrastructure/native_search_engine.dart';
import 'controllers/download_folders_controller.dart';
import 'controllers/search_history_controller.dart';

/// Motores y controladores que viven mientras la app está abierta; las pantallas los reciben
/// por constructor.
class AppServices {
  final ISearchEngine search;
  final IMediaEngine media;
  final IPlayerEngine player;
  final DownloadFoldersController folders;
  final SearchHistoryController history;

  AppServices({
    ISearchEngine? search,
    IMediaEngine? media,
    IPlayerEngine? player,
    DownloadFoldersController? folders,
    SearchHistoryController? history,
  })  : search = search ?? NativeSearchEngine(),
        media = media ?? NativeMediaEngine(),
        player = player ?? NativePlayerEngine(),
        folders = folders ?? DownloadFoldersController(),
        history = history ?? SearchHistoryController();

  void dispose() {
    folders.dispose();
    history.dispose();
  }
}
