import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/domain/models/search_page.dart';
import 'package:argos/domain/models/video_summary.dart';
import 'package:argos/domain/models/watch_entry.dart';
import 'package:argos/domain/ports/channel_engine_port.dart';
import 'package:argos/domain/ports/subscription_store_port.dart';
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
  final requested = <String>[];

  @override
  Future<ChannelPage> videos(String channelId) async {
    requested.add(channelId);
    final videos = videosByChannel[channelId];
    if (videos == null) throw Exception('canal caído');
    return ChannelPage(info: ChannelInfo(id: channelId, name: channelId), page: SearchPage(items: videos));
  }

  @override
  Future<SearchPage> more(String token, ChannelInfo channel) async => const SearchPage(items: []);
}
