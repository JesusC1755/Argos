import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'feed_controller.dart';

/// Qué canales suscritos tienen videos que aún no se han visto en la lista (el punto azul).
///
/// Por cada canal recuerda el video más nuevo que había la última vez que se abrió. Al empezar a
/// seguir un canal, o al cargarlo por primera vez, ese punto de partida se toma sin avisar: solo
/// cuentan como nuevos los videos que aparecen después.
class NewVideosController extends ChangeNotifier {
  static const String _key = 'last_seen_videos';

  final FeedController _feed;

  NewVideosController({required FeedController feed}) : _feed = feed {
    _feed.addListener(_onFeedChanged);
  }

  /// Último video visto por canal.
  Map<String, String> _seen = {};
  bool _loaded = false;

  Future<void> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    _seen = raw == null ? {} : Map<String, String>.from(jsonDecode(raw) as Map);
    _loaded = true;
    _onFeedChanged();
  }

  /// Verdadero si [channelId] tiene videos más nuevos que el último que se vio.
  bool hasNew(String channelId) {
    final seen = _seen[channelId];
    final videos = _feed.videosOf(channelId);
    if (seen == null || videos.isEmpty) return false;
    return videos.first.id != seen;
  }

  /// Anota que se vieron los videos de [channelId] que hay ahora.
  void markSeen(String channelId) {
    final newest = _feed.videosOf(channelId).firstOrNull?.id;
    if (newest == null || _seen[channelId] == newest) return;
    _seen[channelId] = newest;
    _save();
  }

  /// Toma el punto de partida de los canales que se cargan por primera vez.
  void _onFeedChanged() {
    if (!_loaded) return;
    var changed = false;
    for (final id in _feed.loadedChannelIds) {
      if (_seen.containsKey(id)) continue;
      _seen[id] = _feed.videosOf(id).first.id;
      changed = true;
    }
    if (changed) _save();
  }

  Future<void> _save() async {
    notifyListeners();
    await (await SharedPreferences.getInstance()).setString(_key, jsonEncode(_seen));
  }

  @override
  void dispose() {
    _feed.removeListener(_onFeedChanged);
    super.dispose();
  }
}
