import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/models/channel_info.dart';
import '../domain/models/search_page.dart';
import '../domain/ports/channel_engine_port.dart';
import 'youtube/channel_parser.dart';

/// Videos de un canal: la petición la hace el lado nativo (`YouTubeWeb.kt`) y aquí se interpreta.
class NativeChannelEngine implements IChannelEngine {
  static const MethodChannel _channel = MethodChannel('io.github.jesusc1755.argos/engine');

  @override
  Future<ChannelPage> videos(String channelId) async {
    final json = await _request('channelVideos', {'channelId': channelId});
    final info = ChannelParser.parseHeader(json, channelId);
    if (info == null) throw const FormatException('No se pudo leer el canal');
    return ChannelPage(info: info, page: ChannelParser.parseVideos(json, info));
  }

  @override
  Future<SearchPage> more(String token, ChannelInfo channel) async {
    final json = await _request('channelMore', {'token': token});
    return ChannelParser.parseVideos(json, channel);
  }

  Future<Map<String, dynamic>> _request(String method, Map<String, String> arguments) async {
    final json = await _channel.invokeMethod<String>(method, arguments);
    return jsonDecode(json ?? '{}') as Map<String, dynamic>;
  }
}
