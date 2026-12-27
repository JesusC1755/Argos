import 'dart:async';

import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/domain/models/comment.dart';
import 'package:argos/domain/models/download_destination.dart';
import 'package:argos/domain/models/download_progress.dart';
import 'package:argos/domain/models/media_info.dart';
import 'package:argos/domain/models/player_state.dart';
import 'package:argos/domain/models/stream_option.dart';
import 'package:argos/domain/models/subtitle.dart';
import 'package:argos/domain/models/video_details.dart';
import 'package:argos/domain/models/search_page.dart';
import 'package:argos/domain/models/video_summary.dart';
import 'package:argos/domain/models/watch_entry.dart';
import 'package:argos/core/utils/app_version.dart';
import 'package:argos/domain/models/release_info.dart';
import 'package:argos/domain/ports/app_updater_port.dart';
import 'package:argos/domain/ports/channel_engine_port.dart';
import 'package:argos/domain/ports/comments_engine_port.dart';
import 'package:argos/domain/ports/file_picker_port.dart';
import 'package:argos/domain/ports/media_engine_port.dart';
import 'package:argos/domain/ports/picture_in_picture_port.dart';
import 'package:argos/domain/ports/player_engine_port.dart';
import 'package:argos/domain/ports/screen_mode_port.dart';
import 'package:argos/domain/ports/search_engine_port.dart';
import 'package:argos/domain/ports/subtitles_engine_port.dart';
import 'package:argos/domain/ports/share_port.dart';
import 'package:argos/domain/models/share_target.dart';
import 'package:argos/domain/ports/subscription_store_port.dart';
import 'package:argos/domain/ports/video_details_engine_port.dart';
import 'package:argos/domain/ports/watch_history_store_port.dart';

/// Dobles de prueba en memoria de los puertos de almacenamiento y de canales.

VideoSummary video(String id, {String published = 'hace 1 día', int minutes = 10, String? channelId}) => VideoSummary(
      id: id,
      title: id,
      channel: 'canal',
      channelId: channelId,
      duration: Duration(minutes: minutes),
      publishedText: published,
    );

class FakeSubscriptionStore implements ISubscriptionStore {
  final channels = <String, ChannelInfo>{};

  @override
  Future<List<ChannelInfo>> all() async => channels.values.toList();

  @override
  Future<void> add(ChannelInfo channel) async => channels[channel.id] = channel;

  @override
  Future<void> remove(String channelId) async => channels.remove(channelId);
}

/// Datos de video en memoria; con [gates] una petición espera a que el test la complete.
class FakeVideoDetailsEngine implements IVideoDetailsEngine {
  final requested = <String>[];
  final gates = <String, Completer<VideoDetails>>{};
  final byId = <String, VideoDetails>{};
  final savedById = <String, VideoDetails>{};

  @override
  Future<VideoDetails?> cachedDetails(String videoId) async => savedById[videoId];

  /// Páginas de relacionados por token, y los tokens pedidos.
  final morePages = <String, SearchPage>{};
  final moreRequested = <String>[];
  Object? moreFailure;

  @override
  Future<SearchPage> moreRelated(String token) {
    moreRequested.add(token);
    if (moreFailure != null) return Future.error(moreFailure!);
    final page = morePages[token];
    return page == null ? Future.error(Exception('sin página')) : Future.value(page);
  }

  @override
  Future<VideoDetails> details(String videoId) {
    requested.add(videoId);
    final gate = gates[videoId];
    if (gate != null) return gate.future;
    final found = byId[videoId];
    return found == null ? Future.error(Exception('sin datos')) : Future.value(found);
  }
}

/// Búsquedas con resultados fijos por texto; con [gates] una búsqueda espera a que el test la complete.
class FakeSearchEngine implements ISearchEngine {
  final requested = <String>[];
  final results = <String, List<VideoSummary>>{};
  final gates = <String, Completer<SearchPage>>{};
  final failing = <String>{};

  @override
  Future<SearchPage> search(String query) {
    requested.add(query);
    final gate = gates[query];
    if (gate != null) return gate.future;
    if (failing.contains(query)) return Future.error(Exception('sin red'));
    return Future.value(SearchPage(items: results[query] ?? const []));
  }

  @override
  Future<SearchPage> more(String token) async => const SearchPage(items: []);

  @override
  Future<List<String>> suggestions(String query) async => const [];
}

/// Páginas de comentarios por token; con [gates] una petición espera a que el test la complete.
class FakeCommentsEngine implements ICommentsEngine {
  final requested = <String>[];
  final pages = <String, CommentsPage>{};
  final gates = <String, Completer<CommentsPage>>{};
  final savedByVideo = <String, CommentsPage>{};
  Object? failure;

  @override
  Future<CommentsPage?> cachedFirstPage(String videoId) async => savedByVideo[videoId];

  @override
  Future<CommentsPage> firstPage(String videoId, String token) => page(token);

  @override
  Future<CommentsPage> page(String token) {
    requested.add(token);
    final gate = gates[token];
    if (gate != null) return gate.future;
    if (failure != null) return Future.error(failure!);
    final page = pages[token];
    return page == null
        ? Future.error(Exception('sin página'))
        : Future.value(page);
  }
}

/// Pistas y textos fijos; con [trackGates] las pistas de un video esperan a que el test las complete.
class FakeSubtitlesEngine implements ISubtitlesEngine {
  final requestedTracks = <String>[];
  final requestedCues = <String>[];
  final tracksByVideo = <String, List<SubtitleTrack>>{};
  final cuesByUrl = <String, List<SubtitleCue>>{};
  final trackGates = <String, Completer<List<SubtitleTrack>>>{};
  Object? failure;

  @override
  Future<List<SubtitleTrack>> tracks(String videoId) {
    requestedTracks.add(videoId);
    final gate = trackGates[videoId];
    if (gate != null) return gate.future;
    if (failure != null) return Future.error(failure!);
    return Future.value(tracksByVideo[videoId] ?? const []);
  }

  @override
  Future<List<SubtitleCue>> cues(SubtitleTrack track) {
    requestedCues.add(track.url);
    if (failure != null) return Future.error(failure!);
    return Future.value(cuesByUrl[track.url] ?? const []);
  }
}

/// Devuelve el [text] dado (null = el usuario cancela); con [failure] no se puede leer.
class FakeFilePicker implements IFilePicker {
  String? text;
  Object? failure;
  var picks = 0;

  @override
  Future<String?> pickText() async {
    picks++;
    if (failure != null) throw failure!;
    return text;
  }
}

class FakeWatchHistoryStore implements IWatchHistoryStore {
  final entries = <String, WatchEntry>{};

  @override
  Future<List<WatchEntry>> all() async => entries.values.toList()..sort((a, b) => b.watchedAt.compareTo(a.watchedAt));

  @override
  Future<void> upsert(WatchEntry entry) async => entries[entry.video.id] = entry;

  @override
  Future<void> remove(String videoId) async => entries.remove(videoId);

  @override
  Future<void> clear() async => entries.clear();
}

class FakeChannelEngine implements IChannelEngine {
  /// Videos que devuelve cada canal; un canal ausente falla.
  final Map<String, List<VideoSummary>> videosByChannel = {};

  /// Canales que YouTube dice que ya no existen.
  final gone = <String>{};

  /// Cabecera que da cada canal; los que faltan solo traen su nombre.
  final Map<String, ChannelInfo> infoByChannel = {};
  final gates = <String, Completer<ChannelPage>>{};
  final requested = <String>[];

  @override
  Future<ChannelPage> videos(String channelId) async {
    requested.add(channelId);
    final gate = gates[channelId];
    if (gate != null) return gate.future;
    if (gone.contains(channelId)) throw ChannelUnavailableException(channelId);
    final videos = videosByChannel[channelId];
    if (videos == null) throw Exception('canal caído');
    return ChannelPage(info: infoByChannel[channelId] ?? ChannelInfo(id: channelId, name: channelId), page: SearchPage(items: videos));
  }

  @override
  Future<SearchPage> more(String token, ChannelInfo channel) async => const SearchPage(items: []);
}

const hd = StreamOption(label: 'HD (720p)', extension: 'mp4', height: 720);
const fullHd = StreamOption(label: 'Full HD (1080p)', extension: 'mp4', height: 1080);

MediaInfo mediaInfo(String url, {String title = 'título', bool fromCache = false}) => MediaInfo(
      url: url,
      title: title,
      uploader: 'canal',
      thumbnailUrl: 'https://i.ytimg.com/x.jpg',
      fromCache: fromCache,
      videoOptions: const [fullHd, hd],
      audioOptions: const [],
    );

class FakePlayerEngine implements IPlayerEngine {
  final controller = StreamController<PlayerState>.broadcast(sync: true);
  final loads = <({String url, int? height, Duration start})>[];
  final metadata = <({String? title, String? artist, String? thumbnailUrl})>[];
  var stops = 0;
  final keepScreenOnCalls = <bool>[];

  @override
  Stream<PlayerState> get states => controller.stream;

  @override
  Future<void> load(
    String url, {
    int? height,
    Duration start = Duration.zero,
    String? title,
    String? artist,
    String? thumbnailUrl,
  }) async {
    loads.add((url: url, height: height, start: start));
    metadata.add((title: title, artist: artist, thumbnailUrl: thumbnailUrl));
  }

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> seekTo(Duration position) async {}

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> setKeepScreenOn(bool keep) async => keepScreenOnCalls.add(keep);
}

/// Análisis en memoria; con [gates] un análisis espera a que el test lo complete.
class FakeMediaEngine implements IMediaEngine {
  final analyzed = <String>[];
  final gates = <String, Completer<MediaInfo>>{};

  @override
  Future<MediaInfo> analyzeUrl(String url) {
    analyzed.add(url);
    return gates[url]?.future ?? Future.value(mediaInfo(url));
  }

  @override
  Stream<DownloadProgress> download({
    required String url,
    required StreamOption option,
    required DownloadDestination destination,
    required String title,
  }) =>
      const Stream.empty();

  @override
  Future<Stream<DownloadProgress>?> attachToActiveDownload() async => null;
}

class FakeScreenMode implements IScreenMode {
  final calls = <bool>[];

  @override
  Future<void> setFullscreen(bool fullscreen) async => calls.add(fullscreen);
}

class FakeShare implements IShare {
  final available = <ShareTarget>[];
  final sentTo = <({String targetId, String text, String? subject})>[];
  final chooserTexts = <String>[];
  var targetRequests = 0;

  /// Con una puerta, la lectura de las apps espera a que el test la complete (la lectura real tarda).
  Completer<void>? gate;
  var failing = false;

  @override
  Future<List<ShareTarget>> targets() async {
    targetRequests++;
    await gate?.future;
    if (failing) throw Exception('sin acceso a las apps');
    return List.of(available);
  }

  @override
  Future<void> shareTo(ShareTarget target, String text, {String? subject}) async =>
      sentTo.add((targetId: target.id, text: text, subject: subject));

  @override
  Future<void> shareText(String text, {String? subject}) async => chooserTexts.add(text);
}

class FakePictureInPicture implements IPictureInPicture {
  final controller = StreamController<bool>.broadcast(sync: true);
  final autoEnterCalls = <bool>[];
  var entered = 0;
  var canEnter = true;

  @override
  Stream<bool> get changes => controller.stream;

  @override
  Future<void> setAutoEnter(bool enabled) async => autoEnterCalls.add(enabled);

  @override
  Future<bool> enter() async {
    entered++;
    return canEnter;
  }
}

ReleaseInfo release(String version) => ReleaseInfo(
      version: AppVersion.parse(version)!,
      name: 'Argos $version',
      notes: 'Notas',
      apkName: 'Argos-$version-Android-arm64.apk',
      apkUrl: 'https://github.com/x/Argos-$version-Android-arm64.apk',
    );

class FakeAppUpdater implements IAppUpdater {
  String installed = '0.1.0';

  /// Lo que devuelve la consulta; null = el release no trae APK compatible.
  ReleaseInfo? latest;
  Object? checkFailure;
  Object? installFailure;
  InstallResult installResult = InstallResult.started;
  int checks = 0;
  int downloads = 0;
  int installs = 0;

  @override
  Future<String> installedVersion() async => installed;

  @override
  Future<ReleaseInfo?> latestRelease() async {
    checks++;
    if (checkFailure != null) throw checkFailure!;
    return latest;
  }

  @override
  Future<void> download(ReleaseInfo release, {void Function(double progress)? onProgress}) async {
    downloads++;
    onProgress?.call(0.5);
    onProgress?.call(1);
  }

  @override
  Future<InstallResult> install() async {
    installs++;
    if (installFailure != null) throw installFailure!;
    return installResult;
  }
}
