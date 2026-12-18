import 'package:argos/domain/models/subtitle.dart';
import 'package:argos/presentation/controllers/download_controller.dart';
import 'package:argos/presentation/controllers/download_folders_controller.dart';
import 'package:argos/presentation/controllers/now_playing_controller.dart';
import 'package:argos/presentation/controllers/player_controller.dart';
import 'package:argos/presentation/controllers/player_controls_controller.dart';
import 'package:argos/presentation/controllers/subtitles_controller.dart';
import 'package:argos/presentation/controllers/watch_history_controller.dart';
import 'package:argos/presentation/widgets/player_controls_overlay.dart';
import 'package:argos/presentation/widgets/subtitle_overlay.dart';
import 'package:argos/presentation/widgets/subtitles_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

const _es = SubtitleTrack(
    url: 'u-es', languageCode: 'es-419', name: 'Español (Latinoamérica)');
const _en = SubtitleTrack(url: 'u-en', languageCode: 'en', name: 'Inglés');
const _fr = SubtitleTrack(
    url: 'u-es&tlang=fr',
    languageCode: 'fr',
    name: 'Francés',
    isTranslation: true);

void main() {
  group('SubtitleOverlay', () {
    Widget app({String? text, bool controlsVisible = false}) => MaterialApp(
          home: Scaffold(
              body: SubtitleOverlay(
                  text: text,
                  isFullscreen: false,
                  controlsVisible: controlsVisible)),
        );

    testWidgets('dibuja el texto', (tester) async {
      await tester.pumpWidget(app(text: 'Hola mundo'));
      expect(find.text('Hola mundo'), findsOneWidget);
    });

    testWidgets('sin texto no dibuja nada', (tester) async {
      await tester.pumpWidget(app());
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('sube cuando se ven los controles', (tester) async {
      await tester.pumpWidget(app(text: 'Hola', controlsVisible: false));
      final low = tester.getBottomLeft(find.text('Hola')).dy;
      await tester.pumpWidget(app(text: 'Hola', controlsVisible: true));
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(find.text('Hola')).dy, lessThan(low));
    });

    testWidgets('no recibe toques: los deja pasar al video', (tester) async {
      var taps = 0;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Stack(children: [
            Positioned.fill(
                child: GestureDetector(
                    onTap: () => taps++,
                    child: const ColoredBox(color: Colors.black))),
            const SubtitleOverlay(
                text: 'Hola', isFullscreen: false, controlsVisible: false),
          ]),
        ),
      ));
      await tester.tap(find.text('Hola'), warnIfMissed: false);
      expect(taps, 1);
    });
  });

  group('hoja de idiomas', () {
    Future<List<SubtitleTrack?>> open(WidgetTester tester,
        {SubtitleTrack? selected, bool translations = false}) async {
      final chosen = <SubtitleTrack?>[];
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showSubtitlesSheet(context,
                  tracks: [_es, _en, if (translations) _fr],
                  selected: selected,
                  onSelected: chosen.add),
              child: const Text('abrir'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      return chosen;
    }

    testWidgets('lista Desactivados y cada idioma', (tester) async {
      await open(tester);
      expect(find.text('Subtítulos'), findsOneWidget);
      expect(find.text('Desactivados'), findsOneWidget);
      expect(find.text('Español (Latinoamérica)'), findsOneWidget);
      expect(find.text('Inglés'), findsOneWidget);
    });

    testWidgets('marca la pista elegida y Desactivados si no hay ninguna',
        (tester) async {
      await open(tester, selected: _en);
      expect(
          find.descendant(
              of: find.widgetWithText(ListTile, 'Inglés'),
              matching: find.byIcon(Icons.check_rounded)),
          findsOneWidget);
      expect(
          find.descendant(
              of: find.widgetWithText(ListTile, 'Desactivados'),
              matching: find.byIcon(Icons.check_rounded)),
          findsNothing);
    });

    testWidgets('elegir un idioma avisa y cierra la hoja', (tester) async {
      final chosen = await open(tester);
      await tester.tap(find.text('Español (Latinoamérica)'));
      await tester.pumpAndSettle();
      expect(chosen, [_es]);
      expect(find.text('Subtítulos'), findsNothing);
    });

    testWidgets('sin traducciones no enseña esa sección', (tester) async {
      await open(tester);
      expect(find.text('Traducir automáticamente'), findsNothing);
    });

    testWidgets('las traducciones van en su sección y se pueden elegir',
        (tester) async {
      final chosen = await open(tester, translations: true);
      expect(find.text('Traducir automáticamente'), findsOneWidget);
      await tester.tap(find.text('Francés'));
      await tester.pumpAndSettle();
      expect(chosen, [_fr]);
    });

    testWidgets('Desactivados avisa con null', (tester) async {
      final chosen = await open(tester, selected: _es);
      await tester.tap(find.text('Desactivados'));
      await tester.pumpAndSettle();
      expect(chosen, [null]);
    });
  });

  group('botón de subtítulos de los controles', () {
    late FakeSubtitlesEngine engine;
    late NowPlayingController nowPlaying;
    late SubtitlesController subtitles;
    late PlayerController player;
    var captionsTaps = 0;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      captionsTaps = 0;
      engine = FakeSubtitlesEngine();
      player = PlayerController(engine: FakePlayerEngine());
      nowPlaying = NowPlayingController(
        player: player,
        downloads: DownloadController(
            engine: FakeMediaEngine(), folders: DownloadFoldersController()),
        history: WatchHistoryController(store: FakeWatchHistoryStore()),
      );
      subtitles = SubtitlesController(
          engine: engine, nowPlaying: nowPlaying, player: player);
      await nowPlaying.open(video('aaaaaaaaaaa'));
      await Future<void>.delayed(Duration.zero);
    });

    Future<void> pump(WidgetTester tester, {VoidCallback? onQuality}) async {
      final controls = PlayerControlsController(player: player)..show();
      addTearDown(controls.dispose);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: Listenable.merge([subtitles, controls]),
            builder: (context, _) => PlayerControlsOverlay(
              player: player,
              controls: controls,
              subtitles: subtitles,
              isFullscreen: false,
              padding: EdgeInsets.zero,
              onMinimize: () {},
              onCaptions: () => captionsTaps++,
              onQuality: onQuality,
              onPip: () {},
              onToggleFullscreen: () {},
              onPrevious: null,
              onNext: null,
            ),
          ),
        ),
      ));
    }

    testWidgets('al pulsarlo avisa para abrir la lista', (tester) async {
      await pump(tester);
      await tester.tap(find.byIcon(Icons.closed_caption_off_rounded));
      expect(captionsTaps, 1);
    });

    testWidgets('HD queda entre CC y la ventana flotante y abre las calidades', (tester) async {
      var qualityTaps = 0;
      await pump(tester, onQuality: () => qualityTaps++);
      final captions = find.byIcon(Icons.closed_caption_off_rounded);
      final quality = find.byIcon(Icons.hd_outlined);
      final pip = find.byIcon(Icons.picture_in_picture_alt_rounded);

      expect(tester.getCenter(quality).dx, greaterThan(tester.getCenter(captions).dx));
      expect(tester.getCenter(quality).dx, lessThan(tester.getCenter(pip).dx));
      await tester.tap(quality);
      expect(qualityTaps, 1);
      expect(captionsTaps, 0);
    });

    testWidgets('con subtítulos puestos se ve relleno', (tester) async {
      engine.tracksByVideo['aaaaaaaaaaa'] = [_es];
      await subtitles.loadTracks();
      await subtitles.select(_es);
      await pump(tester);
      expect(find.byIcon(Icons.closed_caption_rounded), findsOneWidget);
    });

    testWidgets('en un video sin subtítulos sale desactivado', (tester) async {
      await subtitles.loadTracks();
      await pump(tester);
      final button = tester.widget<IconButton>(find.widgetWithIcon(
          IconButton, Icons.closed_caption_disabled_rounded));
      expect(button.onPressed, isNull);
    });
  });
}
