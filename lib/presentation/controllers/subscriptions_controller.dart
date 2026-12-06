import 'package:flutter/foundation.dart';

import '../../core/logging/app_logger.dart';
import '../../domain/models/channel_info.dart';
import '../../domain/models/subscription_import.dart';
import '../../domain/ports/subscription_store_port.dart';

/// Canales suscritos, ordenados por nombre.
class SubscriptionsController extends ChangeNotifier {
  final ISubscriptionStore _store;

  SubscriptionsController({required ISubscriptionStore store}) : _store = store;

  List<ChannelInfo> _channels = const [];
  bool _isLoaded = false;

  List<ChannelInfo> get channels => _channels;

  /// Falso hasta que se leen del teléfono; evita mostrar "sin suscripciones" por un instante.
  bool get isLoaded => _isLoaded;

  bool isSubscribed(String channelId) => _channels.any((c) => c.id == channelId);

  Future<void> load() async {
    _channels = await _store.all();
    _isLoaded = true;
    notifyListeners();
  }

  Future<void> subscribe(ChannelInfo channel) async {
    await _store.add(channel);
    await load();
  }

  /// Suscribe a los canales de [channels] que aún no lo estaban, con una sola actualización de la lista.
  Future<SubscriptionImport> importChannels(List<ChannelInfo> channels) async {
    final known = _channels.map((c) => c.id).toSet();
    final fresh = [
      for (final channel in channels)
        if (known.add(channel.id)) channel,
    ];
    for (final channel in fresh) {
      await _store.add(channel);
    }
    if (fresh.isNotEmpty) await load();
    return SubscriptionImport(added: fresh.length, alreadyThere: channels.length - fresh.length);
  }

  /// Completa el avatar de un canal suscrito que no lo tenía (p. ej. uno importado de un archivo),
  /// con los datos que dio YouTube al pedir sus videos. No cambia nada más.
  Future<void> completeAvatar(ChannelInfo fetched) async {
    final index = _channels.indexWhere((c) => c.id == fetched.id);
    final avatar = fetched.avatarUrl;
    if (index < 0 || avatar == null || _channels[index].avatarUrl != null) return;
    final current = _channels[index];
    final completed = ChannelInfo(id: current.id, name: current.name, avatarUrl: avatar, handle: current.handle);
    try {
      await _store.add(completed);
    } catch (e, st) {
      talker.warning('No se pudo guardar el avatar de ${current.name}: $e', st);
      return;
    }
    // Durante la espera la lista pudo cambiar (otra suscripción, o esta anulada).
    final now = _channels.indexWhere((c) => c.id == fetched.id);
    if (now < 0) return;
    _channels = [..._channels]..[now] = completed;
    notifyListeners();
  }

  Future<void> unsubscribe(String channelId) async {
    await _store.remove(channelId);
    await load();
  }

  Future<void> toggle(ChannelInfo channel) => isSubscribed(channel.id) ? unsubscribe(channel.id) : subscribe(channel);
}
