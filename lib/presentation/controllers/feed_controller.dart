import 'dart:collection';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/logging/app_logger.dart';
import '../../core/utils/relative_time.dart';
import '../../domain/models/channel_info.dart';
import '../../domain/models/video_summary.dart';
import '../../domain/ports/channel_engine_port.dart';
import 'subscriptions_controller.dart';

/// Novedades de los canales suscritos: los videos recientes de cada uno, del más nuevo al más
/// viejo. Al suscribirse a un canal solo se consulta ese; al anular una suscripción sus videos
/// desaparecen sin pedir nada.
class FeedController extends ChangeNotifier {
  static const int _parallelRequests = 4;
  static const int _perChannel = 15;
  static const int _publishEvery = 10;

  final IChannelEngine _engine;
  final SubscriptionsController _subscriptions;
  final bool Function()? _automaticRequestsPaused;

  FeedController({
    required IChannelEngine engine,
    required SubscriptionsController subscriptions,
    bool Function()? automaticRequestsPaused,
  })
      : _engine = engine,
        _subscriptions = subscriptions,
        _automaticRequestsPaused = automaticRequestsPaused {
    _subscriptions.addListener(_onSubscriptionsChanged);
  }

  final Map<String, List<VideoSummary>> _byChannel = {};
  List<VideoSummary> _items = const [];
  bool _started = false;
  final Set<String> _deferred = {};
  int _loading = 0;
  final Set<String> _failed = {};

  /// Canales que YouTube dice que ya no existen: no se vuelven a pedir hasta actualizar.
  final Set<String> _gone = {};

  /// Canales en cola o en petición: completar los datos de uno (su avatar) avisa a las
  /// suscripciones, y eso no debe volver a pedir los que aún no han respondido.
  final Set<String> _pending = {};

  /// Para descartar las respuestas de una actualización que ya se reemplazó por otra.
  int _generation = 0;

  List<VideoSummary> get items => _items;
  bool get isLoading => _loading > 0;

  /// Videos cargados de [channelId], del más nuevo al más viejo; vacía si aún no responde.
  List<VideoSummary> videosOf(String channelId) => _byChannel[channelId] ?? const [];

  /// Canales suscritos que ya respondieron con al menos un video.
  Iterable<String> get loadedChannelIds => _subscriptions.channels.map((c) => c.id).where((id) => videosOf(id).isNotEmpty);

  /// Hay novedades de algún canal cuya última consulta de videos terminó bien.
  bool get hasFetchedVideos => loadedChannelIds.any(
        (id) => !_failed.contains(id) && !_pending.contains(id) && !_deferred.contains(id),
      );

  /// Canales suscritos que no respondieron en su última carga.
  int get failedChannels => _subscriptions.channels.where((c) => _failed.contains(c.id)).length;

  /// Canales suscritos que ya no existen en YouTube (borrados o cerrados; pasa con las suscripciones
  /// importadas de un archivo antiguo). No cuentan como fallos: reintentar no sirve.
  List<ChannelInfo> get unavailableChannels => _subscriptions.channels.where((c) => _gone.contains(c.id)).toList();

  /// Anula la suscripción a los canales que ya no existen.
  Future<void> removeUnavailable() async {
    for (final channel in unavailableChannels) {
      await _subscriptions.unsubscribe(channel.id);
      _gone.remove(channel.id);
    }
    notifyListeners();
  }

  bool get _automaticPaused => _automaticRequestsPaused?.call() ?? false;

  /// Lee las novedades que aún faltan cuando se muestra Inicio o Suscripciones.
  Future<void> start() {
    if (_automaticPaused) return Future.value();
    _started = true;
    final missing = _missingChannels.where((c) => !_failed.contains(c.id)).toList();
    _deferred.removeAll(missing.map((c) => c.id));
    return missing.isEmpty ? Future.value() : _fetch(missing, automatic: true);
  }

  /// Vuelve a pedir los videos de todos los canales suscritos.
  Future<void> refresh({bool automatic = false}) {
    if (automatic && _automaticPaused) return Future.value();
    if (automatic && _deferred.isNotEmpty) return start();
    _started = true;
    _deferred.clear();
    _generation++;
    if (!automatic) _byChannel.clear();
    _failed.clear();
    _gone.clear();
    _pending.clear();
    return _fetch(_subscriptions.channels, automatic: automatic);
  }

  Iterable<ChannelInfo> get _missingChannels =>
      _subscriptions.channels.where((c) =>
        (!_byChannel.containsKey(c.id) || _deferred.contains(c.id)) && !_pending.contains(c.id) && !_gone.contains(c.id));

  void _onSubscriptionsChanged() {
    if (!_started) return;
    _deferred.retainAll(_subscriptions.channels.map((c) => c.id));
    _publish();
    if (_automaticPaused) return;
    final missing = _missingChannels.toList();
    if (missing.isNotEmpty) {
      _deferred.removeAll(missing.map((c) => c.id));
      _fetch(missing, automatic: true);
    }
  }

  Future<void> _fetch(List<ChannelInfo> channels, {required bool automatic}) async {
    final generation = _generation;
    final queue = Queue.of(channels);
    _pending.addAll(channels.map((c) => c.id));
    var answered = 0;
    _loading++;
    notifyListeners();

    Future<void> worker() async {
      while (queue.isNotEmpty && generation == _generation && (!automatic || !_automaticPaused)) {
        final channel = queue.removeFirst();
        try {
          final fetched = await _engine.videos(channel.id);
          if (generation != _generation) return;
          _byChannel[channel.id] = fetched.page.items.take(_perChannel).toList();
          _failed.remove(channel.id);
          _pending.remove(channel.id);
          await _subscriptions.completeAvatar(fetched.info);
        } on ChannelUnavailableException {
          if (generation != _generation) return;
          talker.info('El canal ${channel.name} ya no existe en YouTube');
          _byChannel.remove(channel.id);
          _gone.add(channel.id);
          _failed.remove(channel.id);
          _pending.remove(channel.id);
        } catch (e, st) {
          if (generation != _generation) return;
          talker.error('No se pudieron cargar los videos de ${channel.name}', e, st);
          _failed.add(channel.id);
          _pending.remove(channel.id);
        }
        // Con muchos canales (una importación) las novedades se van viendo por tandas.
        if (++answered % _publishEvery == 0) _publish();
      }
    }

    await Future.wait(List.generate(min(_parallelRequests, channels.length), (_) => worker()));
    if (generation == _generation && queue.isNotEmpty) {
      final remaining = queue.map((channel) => channel.id);
      _deferred.addAll(remaining);
      _pending.removeAll(remaining);
    }
    _loading--;
    _publish();
  }

  /// Une los videos de los canales suscritos, del más nuevo al más viejo; los de fecha ilegible van al final.
  void _publish() {
    final ids = _subscriptions.channels.map((c) => c.id).toSet();
    final videos = [
      for (final entry in _byChannel.entries)
        if (ids.contains(entry.key)) ...entry.value,
    ];
    final indexed = videos.indexed.toList()
      ..sort((a, b) {
        final ageA = RelativeTime.age(a.$2.publishedText);
        final ageB = RelativeTime.age(b.$2.publishedText);
        final byAge = switch ((ageA, ageB)) {
          (null, null) => 0,
          (null, _) => 1,
          (_, null) => -1,
          (final x?, final y?) => x.compareTo(y),
        };
        return byAge != 0 ? byAge : a.$1.compareTo(b.$1);
      });
    _items = [for (final (_, video) in indexed) video];
    notifyListeners();
  }

  @override
  void dispose() {
    _subscriptions.removeListener(_onSubscriptionsChanged);
    super.dispose();
  }
}
