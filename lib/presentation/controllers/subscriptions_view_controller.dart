import 'package:flutter/foundation.dart';

import '../../core/utils/relative_time.dart';
import '../../domain/models/video_summary.dart';
import 'feed_controller.dart';
import 'new_videos_controller.dart';
import 'subscriptions_controller.dart';
import 'watch_history_controller.dart';

/// Los filtros de la pestaña Suscripciones.
enum SubscriptionsFilter { all, today, unwatched, resume }

/// Lo que se muestra en la pestaña Suscripciones: los videos de los canales suscritos, filtrados por
/// un canal (el que se toca en la fila de avatares) y por un criterio.
class SubscriptionsViewController extends ChangeNotifier {
  static const Duration _today = Duration(days: 1);

  final FeedController _feed;
  final SubscriptionsController _subscriptions;
  final WatchHistoryController _history;
  final NewVideosController _newVideos;

  SubscriptionsViewController({
    required FeedController feed,
    required SubscriptionsController subscriptions,
    required WatchHistoryController history,
    required NewVideosController newVideos,
  })  : _feed = feed,
        _subscriptions = subscriptions,
        _history = history,
        _newVideos = newVideos;

  String? _selectedChannelId;
  SubscriptionsFilter _filter = SubscriptionsFilter.all;

  SubscriptionsFilter get filter => _filter;

  /// El canal elegido; null si no hay ninguno o si ya se anuló su suscripción.
  String? get selectedChannelId {
    final id = _selectedChannelId;
    return id != null && _subscriptions.isSubscribed(id) ? id : null;
  }

  /// Elige [channelId]; si ya estaba elegido, lo suelta. Elegirlo cuenta como haber visto sus novedades.
  void toggleChannel(String channelId) {
    if (selectedChannelId == channelId) {
      _selectedChannelId = null;
    } else {
      _selectedChannelId = channelId;
      _newVideos.markSeen(channelId);
    }
    notifyListeners();
  }

  void setFilter(SubscriptionsFilter filter) {
    if (filter == _filter) return;
    _filter = filter;
    notifyListeners();
  }

  /// Videos del feed que cumplen el canal y el filtro elegidos, del más nuevo al más viejo.
  List<VideoSummary> get videos {
    final channelId = selectedChannelId;
    return [
      for (final video in _feed.items)
        if ((channelId == null || video.channelId == channelId) && _matches(video)) video,
    ];
  }

  bool _matches(VideoSummary video) => switch (_filter) {
        SubscriptionsFilter.all => true,
        SubscriptionsFilter.today => _isFromToday(video),
        SubscriptionsFilter.unwatched => _history.progressOf(video.id) == null,
        SubscriptionsFilter.resume => _history.resumeAt(video.id) != null,
      };

  /// Publicado en las últimas 24 horas; un texto de fecha ilegible no cuenta.
  bool _isFromToday(VideoSummary video) {
    final age = RelativeTime.age(video.publishedText);
    return age != null && age < _today;
  }
}
