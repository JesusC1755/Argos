import 'package:flutter/foundation.dart';

import '../../domain/models/channel_info.dart';
import '../../domain/ports/subscription_store_port.dart';

/// Canales suscritos, ordenados por nombre.
class SubscriptionsController extends ChangeNotifier {
  final ISubscriptionStore _store;

  SubscriptionsController({required ISubscriptionStore store}) : _store = store;

  List<ChannelInfo> _channels = const [];

  List<ChannelInfo> get channels => _channels;

  bool isSubscribed(String channelId) => _channels.any((c) => c.id == channelId);

  Future<void> load() async {
    _channels = await _store.all();
    notifyListeners();
  }

  Future<void> subscribe(ChannelInfo channel) async {
    await _store.add(channel);
    await load();
  }

  Future<void> unsubscribe(String channelId) async {
    await _store.remove(channelId);
    await load();
  }

  Future<void> toggle(ChannelInfo channel) => isSubscribed(channel.id) ? unsubscribe(channel.id) : subscribe(channel);
}
