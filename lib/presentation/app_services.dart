import '../domain/ports/channel_engine_port.dart';
import '../domain/ports/media_engine_port.dart';
import '../domain/ports/player_engine_port.dart';
import '../domain/ports/search_engine_port.dart';
import '../infrastructure/native_channel_engine.dart';
import '../infrastructure/native_media_engine.dart';
import '../infrastructure/native_player_engine.dart';
import '../infrastructure/native_search_engine.dart';
import '../infrastructure/storage/argos_database.dart';
import '../infrastructure/storage/sqlite_subscription_store.dart';
import '../infrastructure/storage/sqlite_watch_history_store.dart';
import 'controllers/download_folders_controller.dart';
import 'controllers/feed_controller.dart';
import 'controllers/search_history_controller.dart';
import 'controllers/subscriptions_controller.dart';
import 'controllers/watch_history_controller.dart';

/// Motores y controladores que viven mientras la app está abierta; las pantallas los reciben
/// por constructor.
class AppServices {
  final ISearchEngine search;
  final IChannelEngine channels;
  final IMediaEngine media;
  final IPlayerEngine player;
  final DownloadFoldersController folders;
  final SearchHistoryController searchHistory;
  final WatchHistoryController watchHistory;
  final SubscriptionsController subscriptions;
  final FeedController feed;

  AppServices._({
    required this.search,
    required this.channels,
    required this.media,
    required this.player,
    required this.folders,
    required this.searchHistory,
    required this.watchHistory,
    required this.subscriptions,
    required this.feed,
  });

  /// Abre la base local y crea los motores y controladores. Los datos se leen con [load].
  static Future<AppServices> create() async {
    final database = await ArgosDatabase.open();
    final channels = NativeChannelEngine();
    final subscriptions = SubscriptionsController(store: SqliteSubscriptionStore(database));
    return AppServices._(
      search: NativeSearchEngine(),
      channels: channels,
      media: NativeMediaEngine(),
      player: NativePlayerEngine(),
      folders: DownloadFoldersController(),
      searchHistory: SearchHistoryController(),
      watchHistory: WatchHistoryController(store: SqliteWatchHistoryStore(database)),
      subscriptions: subscriptions,
      feed: FeedController(engine: channels, subscriptions: subscriptions),
    );
  }

  /// Lee del teléfono carpetas, historiales y suscripciones. Al cargar las suscripciones, el
  /// feed pide solo los videos de sus canales.
  Future<void> load() => Future.wait([folders.load(), searchHistory.load(), watchHistory.load(), subscriptions.load()]);
}
