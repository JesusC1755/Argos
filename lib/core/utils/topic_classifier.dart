import '../../domain/models/video_summary.dart';
import '../../domain/models/video_topic.dart';
import 'query_channel_matcher.dart';

/// Adivina de qué temas es un video por las palabras de su título y de su canal. No hace falta
/// que sea perfecto: solo agrupa lo que el usuario ve para ofrecerle filtros como «Música».
class TopicClassifier {
  /// Una música de esta duración o más es casi seguro una recopilación (un mix).
  static const Duration _longMix = Duration(minutes: 40);

  /// «Official Video», «Official HD Video», «Video Oficial», «Official Audio»…: lo que ponen los
  /// videoclips y lanzamientos de música entre paréntesis.
  static final RegExp _officialRelease = RegExp(r' (official|oficial|offiziell)( [a-z0-9]+){0,3} (video|audio|videoclip|visualizer|visualiser|lyric) ');

  /// Palabras o frases (sin tildes ni signos, en minúsculas) que delatan cada tema.
  static const Map<VideoTopic, List<String>> _keywords = {
    VideoTopic.music: [
      'official video', 'video oficial', 'videoclip', 'video clip', 'music video', 'official audio', 'audio oficial',
      'lyrics', 'lyric video', 'letra', 'topic', 'remix', 'concierto', 'live in', 'live at', 'live from', 'cancion', 'canciones', 'song', 'songs', 'feat', 'ft',
      'reggaeton', 'salsa', 'bachata', 'rock', 'pop', 'rap', 'trap', 'balada', 'vallenato', 'cumbia', 'musica', 'music', 'album', 'karaoke',
    ],
    VideoTopic.mixes: [
      'mix', 'megamix', 'mixtape', 'enganchado', 'enganchados', 'dj set', 'dj', 'playlist', 'recopilacion', 'lo mejor de', 'exitos',
    ],
    VideoTopic.gaming: [
      'gameplay', 'videojuego', 'videojuegos', 'let s play', 'walkthrough', 'minecraft', 'fortnite', 'roblox', 'gta', 'free fire',
      'freefire', 'valorant', 'league of legends', 'call of duty', 'warzone', 'fifa', 'ea fc', 'pokemon', 'zelda', 'mario',
      'playstation', 'ps5', 'ps4', 'xbox', 'nintendo', 'gaming', 'gamer', 'speedrun', 'elden ring', 'genshin', 'streamer',
    ],
    VideoTopic.podcasts: ['podcast', 'podcasts', 'episodio', 'entrevista'],
    VideoTopic.news: ['noticias', 'noticiero', 'news', 'ultima hora', 'telediario', 'breaking'],
    VideoTopic.sports: ['futbol', 'football', 'partido', 'goles', 'nba', 'ufc', 'formula 1', 'f1', 'liga', 'champions', 'deportes', 'mundial', 'beisbol', 'boxeo'],
    VideoTopic.cooking: ['receta', 'recetas', 'cocina', 'cocinar', 'postre', 'postres', 'chef'],
    VideoTopic.tech: [
      'tecnologia', 'iphone', 'android', 'samsung', 'inteligencia artificial', 'programacion', 'python', 'linux', 'unboxing', 'gadget', 'gadgets',
    ],
    VideoTopic.movies: ['pelicula', 'peliculas', 'trailer', 'serie', 'series', 'netflix', 'capitulo', 'anime'],
  };

  /// Los temas de [video]; vacío si no encaja en ninguno.
  static Set<VideoTopic> of(VideoSummary video) {
    final words = QueryChannelMatcher.words('${video.title} ${video.channel}');
    final text = ' ${words.join(' ')} ';
    final topics = {
      for (final entry in _keywords.entries)
        if (entry.value.any((keyword) => text.contains(' $keyword '))) entry.key,
    };
    // «JuanesVEVO» es una sola palabra, así que se mira aparte.
    if (words.any((word) => word.endsWith('vevo')) || _officialRelease.hasMatch(text)) topics.add(VideoTopic.music);
    // Un mix es música; y una música muy larga es casi seguro un mix.
    if (topics.contains(VideoTopic.mixes)) topics.add(VideoTopic.music);
    if (topics.contains(VideoTopic.music) && video.duration >= _longMix) topics.add(VideoTopic.mixes);
    return topics;
  }
}
