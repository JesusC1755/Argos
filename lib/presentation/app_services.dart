import 'dart:async';

import '../domain/ports/channel_engine_port.dart';
import '../domain/ports/links_port.dart';
import '../domain/ports/search_engine_port.dart';
import '../infrastructure/native_app_updater.dart';
import '../infrastructure/native_channel_engine.dart';
import '../infrastructure/native_comments_engine.dart';
import '../infrastructure/native_file_picker.dart';
import '../infrastructure/native_links.dart';
import '../infrastructure/native_media_engine.dart';
import '../infrastructure/native_pip_engine.dart';
import '../infrastructure/native_player_engine.dart';
import '../infrastructure/native_search_engine.dart';
import '../infrastructure/native_share.dart';
import '../infrastructure/native_subtitles_engine.dart';
import '../infrastructure/native_video_details_engine.dart';
import '../infrastructure/storage/argos_database.dart';
import '../infrastructure/storage/sqlite_home_feed_store.dart';
import '../infrastructure/storage/sqlite_subscription_store.dart';
import '../infrastructure/storage/sqlite_watch_history_store.dart';
import '../infrastructure/storage/video_page_cache.dart';
import '../infrastructure/system_screen_mode.dart';
import 'controllers/comments_controller.dart';
import 'controllers/download_controller.dart';
import 'controllers/download_folders_controller.dart';
import 'controllers/feed_controller.dart';
import 'controllers/fullscreen_controller.dart';
import 'controllers/home_feed_controller.dart';
import 'controllers/new_videos_controller.dart';
import 'controllers/now_playing_controller.dart';
import 'controllers/pip_controller.dart';
import 'controllers/playback_queue_controller.dart';
import 'controllers/player_controller.dart';
import 'controllers/related_videos_controller.dart';
import 'controllers/search_history_controller.dart';
import 'controllers/share_controller.dart';
import 'controllers/subscriptions_controller.dart';
import 'controllers/subscriptions_import_controller.dart';
import 'controllers/subtitles_controller.dart';
import 'controllers/update_controller.dart';
import 'controllers/video_details_controller.dart';
import 'controllers/watch_history_controller.dart';

/// Motores y controladores que viven mientras la app está abierta; las pantallas los reciben
/// por constructor.
class AppServices {
  final ISearchEngine search;
  final IChannelEngine channels;
  final ShareController share;
  final ILinks links;
  final PlayerController player;
  final DownloadController downloads;
  final NowPlayingController nowPlaying;
  final PipController pip;
  final UpdateController updates;
  final DownloadFoldersController folders;
  final SearchHistoryController searchHistory;
  final WatchHistoryController watchHistory;
  final SubscriptionsController subscriptions;
  final SubscriptionsImportController subscriptionsImport;
  final FeedController feed;
  final HomeFeedController home;
  final NewVideosController newVideos;
  final VideoDetailsController videoDetails;
  final RelatedVideosController related;
  final CommentsController comments;
  final SubtitlesController subtitles;
  final FullscreenController fullscreen;
  final PlaybackQueueController queue;

  AppServices._({
    required this.search,
    required this.channels,
    required this.share,
    required this.links,
    required this.player,
    required this.downloads,
    required this.nowPlaying,
    required this.pip,
    required this.updates,
    required this.folders,
    required this.searchHistory,
    required this.watchHistory,
    required this.subscriptions,
    required this.subscriptionsImport,
    required this.feed,
    required this.home,
    required this.newVideos,
    required this.videoDetails,
    required this.related,
    required this.comments,
    required this.subtitles,
    required this.fullscreen,
    required this.queue,
  });

  /// Abre la base local y crea los motores y controladores. Los datos se leen con [load].
  static Future<AppServices> create() async {
    final database = await ArgosDatabase.open();
    final videoPageCache = VideoPageCache(database);
    final channels = NativeChannelEngine();
    final subscriptions = SubscriptionsController(store: SqliteSubscriptionStore(database));
    final folders = DownloadFoldersController();
    final watchHistory = WatchHistoryController(store: SqliteWatchHistoryStore(database));
    final player = PlayerController(engine: NativePlayerEngine());
    final downloads = DownloadController(engine: NativeMediaEngine(), folders: folders);
    final nowPlaying = NowPlayingController(player: player, downloads: downloads, history: watchHistory);
    bool automaticRequestsPaused() => nowPlaying.verificationPending;
    final feed = FeedController(engine: channels, subscriptions: subscriptions, automaticRequestsPaused: automaticRequestsPaused);
    final detailsEngine = NativeVideoDetailsEngine(videoPageCache);
    final videoDetails = VideoDetailsController(engine: detailsEngine, nowPlaying: nowPlaying);
    final searchHistory = SearchHistoryController();
    final searchEngine = NativeSearchEngine();
    return AppServices._(
      search: searchEngine,
      channels: channels,
      share: ShareController(engine: NativeShare()),
      links: NativeLinks(),
      player: player,
      downloads: downloads,
      nowPlaying: nowPlaying,
      pip: PipController(engine: NativePipEngine()),
      updates: UpdateController(updater: NativeAppUpdater()),
      folders: folders,
      searchHistory: searchHistory,
      watchHistory: watchHistory,
      subscriptions: subscriptions,
      subscriptionsImport: SubscriptionsImportController(picker: NativeFilePicker(), subscriptions: subscriptions),
      feed: feed,
      home: HomeFeedController(
        search: searchEngine,
        details: detailsEngine,
        feed: feed,
        subscriptions: subscriptions,
        history: watchHistory,
        searches: searchHistory,
        automaticRequestsPaused: automaticRequestsPaused,
        store: SqliteHomeFeedStore(database),
      ),
      newVideos: NewVideosController(feed: feed),
      videoDetails: videoDetails,
      related: RelatedVideosController(
        engine: detailsEngine,
        details: videoDetails,
        subscriptions: subscriptions,
        history: watchHistory,
        searches: searchHistory,
      ),
      comments: CommentsController(
        engine: NativeCommentsEngine(videoPageCache),
        details: videoDetails,
        player: player,
        automaticRequestsPaused: automaticRequestsPaused,
      ),
      subtitles: SubtitlesController(engine: NativeSubtitlesEngine(), nowPlaying: nowPlaying, player: player),
      fullscreen: FullscreenController(screenMode: SystemScreenMode(), nowPlaying: nowPlaying),
      queue: PlaybackQueueController(nowPlaying: nowPlaying, videoDetails: videoDetails),
    );
  }

  /// Datos locales que necesitan Inicio y Suscripciones antes de consultar YouTube.
  late final Future<void> feedDataReady = Future.wait([
    searchHistory.load(),
    watchHistory.load(),
    subscriptions.load(),
    home.loadCached(),
  ]);

  /// Lee los datos del teléfono y busca en segundo plano una versión nueva.
  Future<void> load() {
    // La lista de apps para compartir tarda; se lee por detrás y no retrasa el arranque.
    unawaited(share.refresh());
    return Future.wait([
      fullscreen.reset(),
      folders.load(),
      feedDataReady,
      newVideos.load(),
      pip.load(),
      subtitles.load(),
      queue.load(),
      updates.checkOnStartup(),
    ]);
  }
}
