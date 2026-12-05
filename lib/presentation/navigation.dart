import 'package:flutter/material.dart';

import '../domain/models/video_summary.dart';
import 'app_services.dart';
import 'screens/channel_screen.dart';
import 'screens/search_results_screen.dart';
import 'screens/search_screen.dart';
import 'screens/watch_screen.dart';

/// Pantallas que se abren encima de la barra inferior.
void openSearch(BuildContext context, AppServices services) =>
    _push(context, SearchScreen(services: services));

void openSearchResults(BuildContext context, AppServices services, String query) =>
    _push(context, SearchResultsScreen(services: services, query: query));

void openVideo(BuildContext context, AppServices services, VideoSummary video) =>
    _push(context, WatchScreen(services: services, video: video));

/// Se completa al volver de la pantalla del canal.
Future<void> openChannel(BuildContext context, AppServices services, String channelId) =>
    _push(context, ChannelScreen(services: services, channelId: channelId));

Future<void> _push(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
