import 'package:flutter/material.dart';

import '../domain/models/video_summary.dart';
import 'app_services.dart';
import 'screens/all_subscriptions_screen.dart';
import 'screens/channel_screen.dart';
import 'screens/search_results_screen.dart';
import 'screens/search_screen.dart';
import 'screens/watch_screen.dart';

/// Búsqueda, resultados y canal se abren dentro de la pestaña actual, con la barra inferior a la
/// vista. El video va a pantalla completa, sobre toda la app.
void openSearch(BuildContext context, AppServices services) =>
    _push(context, SearchScreen(services: services));

/// Abre la búsqueda con [query] ya escrito y devuelve lo que se elija; null si se vuelve atrás.
Future<String?> pickSearchQuery(BuildContext context, AppServices services, String query) =>
    Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => SearchScreen(services: services, initialQuery: query, returnsQuery: true)),
    );

void openSearchResults(BuildContext context, AppServices services, String query) =>
    _push(context, SearchResultsScreen(services: services, query: query));

void openVideo(BuildContext context, AppServices services, VideoSummary video) =>
    _push(context, WatchScreen(services: services, video: video), fullScreen: true);

/// Se completa al volver de la pantalla del canal. Abrirlo cuenta como haber visto sus novedades.
Future<void> openChannel(BuildContext context, AppServices services, String channelId) {
  services.newVideos.markSeen(channelId);
  return _push(context, ChannelScreen(services: services, channelId: channelId));
}

void openAllSubscriptions(BuildContext context, AppServices services) =>
    _push(context, AllSubscriptionsScreen(services: services));

Future<void> _push(BuildContext context, Widget screen, {bool fullScreen = false}) =>
    Navigator.of(context, rootNavigator: fullScreen).push(MaterialPageRoute<void>(builder: (_) => screen));
