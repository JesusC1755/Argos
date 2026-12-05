import '../models/channel_info.dart';

/// Canales a los que se está suscrito, guardados solo en el teléfono.
abstract class ISubscriptionStore {
  Future<List<ChannelInfo>> all();

  /// Añade [channel]; si ya estaba, actualiza su nombre y avatar.
  Future<void> add(ChannelInfo channel);

  Future<void> remove(String channelId);
}
