import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/logging/app_logger.dart';
import '../../domain/models/subtitle.dart';
import '../../domain/ports/subtitles_engine_port.dart';
import 'now_playing_controller.dart';
import 'player_controller.dart';

/// Los subtítulos del video que suena. Las pistas del video solo se piden al pulsar CC (o, si ya se
/// tenían puestos, cuando el video ya suena), y de la elegida se descargan los textos; la línea que
/// toca según la posición del reproductor sale de [lineAt].
///
/// Se recuerda si estaban puestos y en qué idioma: el siguiente video los pone solo, con la pista de
/// ese idioma si la tiene. Se esperan a que el video suene para no competir con las peticiones que
/// hacen falta para empezar a verlo.
class SubtitlesController extends ChangeNotifier {
  static const String _enabledKey = 'subtitles_enabled';
  static const String _languageKey = 'subtitles_language';

  final ISubtitlesEngine _engine;
  final NowPlayingController _nowPlaying;
  final PlayerController _player;

  SubtitlesController(
      {required ISubtitlesEngine engine, required NowPlayingController nowPlaying, required PlayerController player})
      : _engine = engine,
        _nowPlaying = nowPlaying,
        _player = player {
    _nowPlaying.addListener(_onNowPlayingChanged);
    _player.addListener(_onPlayerChanged);
  }

  /// Hay que poner los subtítulos recordados en cuanto el video suene.
  bool _autoLoadPending = false;

  String? _videoId;
  List<SubtitleTrack>? _tracks;
  SubtitleTrack? _selected;
  List<SubtitleCue> _cues = const [];
  bool _isLoading = false;
  String? _error;

  bool _wantsSubtitles = false;
  String? _language;

  /// Para descartar las respuestas de un video que ya se cambió por otro.
  int _generation = 0;

  /// Las pistas del video; vacía mientras no se han pedido o si no tiene.
  List<SubtitleTrack> get tracks => _tracks ?? const [];

  /// Ya se sabe qué pistas tiene el video.
  bool get tracksLoaded => _tracks != null;

  /// Se pidieron las pistas y el video no tiene ninguna.
  bool get hasNone => _tracks != null && _tracks!.isEmpty;

  /// La pista que se está enseñando; null si están quitados.
  SubtitleTrack? get selected => _selected;

  /// Se están pidiendo las pistas o los textos.
  bool get isLoading => _isLoading;

  /// Último error en texto; null si no hubo.
  String? get error => _error;

  /// Lee del teléfono si los subtítulos estaban puestos y en qué idioma.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _wantsSubtitles = prefs.getBool(_enabledKey) ?? false;
    _language = prefs.getString(_languageKey);
  }

  void _onNowPlayingChanged() {
    final id = _nowPlaying.video?.id;
    if (id != _videoId) {
      _videoId = id;
      _generation++;
      _tracks = null;
      _selected = null;
      _cues = const [];
      _error = null;
      _isLoading = false;
      _autoLoadPending = id != null && _wantsSubtitles;
      notifyListeners();
    }
    _onPlayerChanged();
  }

  void _onPlayerChanged() {
    if (!_autoLoadPending || _nowPlaying.isPreparing || _nowPlaying.verificationPending || !_player.state.isPlaying) return;
    _autoLoadPending = false;
    loadTracks();
  }

  /// Pide las pistas del video que suena si aún no se tienen; si estaban puestos los subtítulos,
  /// enseña los del idioma recordado.
  Future<void> loadTracks() async {
    final id = _videoId;
    if (id == null || _tracks != null || _isLoading) return;
    _autoLoadPending = false;
    final generation = _generation;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final tracks = await _engine.tracks(id);
      if (generation != _generation) return;
      _tracks = tracks;
      final preferred = _wantsSubtitles ? _pick(tracks) : null;
      if (preferred != null) {
        await _showTrack(preferred, generation);
        return;
      }
    } catch (e, st) {
      if (generation != _generation) return;
      talker.error('No se pudieron pedir los subtítulos', e, st);
      _error = 'No se pudieron cargar los subtítulos';
    }
    _isLoading = false;
    notifyListeners();
  }

  /// Enseña [track], y lo recuerda; con null quita los subtítulos.
  Future<void> select(SubtitleTrack? track) async {
    final prefs = await SharedPreferences.getInstance();
    _wantsSubtitles = track != null;
    await prefs.setBool(_enabledKey, _wantsSubtitles);
    if (track == null) {
      _generation++;
      _selected = null;
      _cues = const [];
      _isLoading = false;
      _error = null;
      notifyListeners();
      return;
    }
    _language = track.languageCode;
    await prefs.setString(_languageKey, track.languageCode);
    _isLoading = true;
    _error = null;
    notifyListeners();
    await _showTrack(track, _generation);
  }

  Future<void> _showTrack(SubtitleTrack track, int generation) async {
    try {
      final cues = await _engine.cues(track);
      if (generation != _generation) return;
      _cues = [...cues]..sort((a, b) => a.start.compareTo(b.start));
      _selected = track;
    } catch (e, st) {
      if (generation != _generation) return;
      talker.error('No se pudieron descargar los subtítulos', e, st);
      _error = track.isTranslation
          ? 'YouTube no pudo traducir los subtítulos ahora. Prueba más tarde o con otro idioma'
          : 'No se pudieron cargar los subtítulos';
    }
    _isLoading = false;
    notifyListeners();
  }

  /// La pista del idioma recordado: la escrita a mano antes que la automática y esta antes que la
  /// traducida, y la del mismo idioma aunque cambie la región (`es` por `es-419`) si no hay otra.
  SubtitleTrack? _pick(List<SubtitleTrack> tracks) {
    final language = _language;
    if (language == null) return null;
    final base = language.split('-').first;
    bool exact(SubtitleTrack t) => t.languageCode == language;
    bool sameLanguage(SubtitleTrack t) => t.language == base;
    int rank(SubtitleTrack t) => t.isTranslation ? 2 : (t.isAutoGenerated ? 1 : 0);
    for (final test in [exact, sameLanguage]) {
      final matches = tracks.where(test);
      if (matches.isNotEmpty) return matches.reduce((best, t) => rank(t) < rank(best) ? t : best);
    }
    return null;
  }

  /// El texto que toca enseñar en [position]; null si no hay subtítulos puestos o no hay ninguno en ese momento.
  String? lineAt(Duration position) {
    if (_cues.isEmpty) return null;
    // Búsqueda binaria del último texto que ya empezó; se miran unos pocos hacia atrás porque pueden solaparse.
    var low = 0;
    var high = _cues.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (_cues[mid].start <= position) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    for (var i = low - 1; i >= 0 && i >= low - 3; i--) {
      if (_cues[i].end > position) return _cues[i].text;
    }
    return null;
  }

  @override
  void dispose() {
    _nowPlaying.removeListener(_onNowPlayingChanged);
    _player.removeListener(_onPlayerChanged);
    super.dispose();
  }
}
