import 'package:flutter/material.dart';

import '../domain/models/video_summary.dart';
import 'app_services.dart';
import 'screens/all_subscriptions_screen.dart';
import 'screens/channel_screen.dart';
import 'screens/search_results_screen.dart';
import 'screens/search_screen.dart';

/// Búsqueda, resultados y canal se abren dentro de la pestaña actual, con la barra inferior a la
/// vista.
void openSearch(BuildContext context, AppServices services) =>
    _push(context, SearchScreen(services: services));

/// Abre la búsqueda con [query] ya escrito y devuelve lo que se elija; null si se vuelve atrás.
Future<String?> pickSearchQuery(BuildContext context, AppServices services, String query) =>
    Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => SearchScreen(services: services, initialQuery: query, returnsQuery: true)),
    );

void openSearchResults(BuildContext context, AppServices services, String query) =>
    _push(context, SearchResultsScreen(services: services, query: query));

/// Pone el video en pantalla completa. No es una pantalla aparte: es el panel del reproductor,
/// que se recoge a la tarjeta flotante y se amplía desde ella.
void openVideo(AppServices services, VideoSummary video) {
  services.nowPlaying.open(video);
  services.nowPlaying.setExpanded(true);
}

/// Se completa al volver de la pantalla del canal. Abrirlo cuenta como haber visto sus novedades.
Future<void> openChannel(BuildContext context, AppServices services, String channelId) =>
    openChannelOn(Navigator.of(context), services, channelId);

/// Igual que [openChannel], sobre la pila de pantallas [navigator] (la de una pestaña).
Future<void> openChannelOn(NavigatorState navigator, AppServices services, String channelId) {
  services.newVideos.markSeen(channelId);
  return navigator.push(MaterialPageRoute<void>(builder: (_) => ChannelScreen(services: services, channelId: channelId)));
}

void openAllSubscriptions(BuildContext context, AppServices services) =>
    _push(context, AllSubscriptionsScreen(services: services));

Future<void> _push(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
