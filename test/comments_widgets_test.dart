import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/domain/models/comment.dart';
import 'package:argos/domain/models/video_details.dart';
import 'package:argos/presentation/controllers/comments_controller.dart';
import 'package:argos/presentation/controllers/download_controller.dart';
import 'package:argos/presentation/controllers/download_folders_controller.dart';
import 'package:argos/presentation/controllers/now_playing_controller.dart';
import 'package:argos/presentation/controllers/player_controller.dart';
import 'package:argos/presentation/controllers/video_details_controller.dart';
import 'package:argos/presentation/controllers/watch_history_controller.dart';
import 'package:argos/presentation/widgets/comment_tile.dart';
import 'package:argos/presentation/widgets/comments_card.dart';
import 'package:argos/presentation/widgets/comments_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

const _long = 'Un comentario muy largo. '
    'Línea 1\nLínea 2\nLínea 3\nLínea 4\nLínea 5\nLínea 6\nLínea 7\nLínea 8 final';

void main() {
  Widget app(Widget child) => MaterialApp(home: Scaffold(body: child));

  group('CommentTile', () {
    testWidgets('muestra autor, tiempo, texto, me gusta y respuestas',
        (tester) async {
      await tester.pumpWidget(app(const CommentTile(
        comment: Comment(
            id: 'a',
            author: '@ana',
            text: 'Hola mundo',
            publishedText: 'hace 2 años',
            likesText: '74 K',
            replyCountText: '746'),
      )));
      expect(find.text('@ana · hace 2 años'), findsOneWidget);
      expect(find.text('Hola mundo'), findsOneWidget);
      expect(find.text('74 K'), findsOneWidget);
      expect(find.text('746'), findsOneWidget);
    });

    testWidgets('sin me gusta ni respuestas no dibuja sus números',
        (tester) async {
      await tester.pumpWidget(app(const CommentTile(
          comment: Comment(id: 'a', author: '@ana', text: 'Hola'))));
      expect(find.byIcon(Icons.chat_bubble_outline_rounded), findsNothing);
    });

    testWidgets('un texto largo se recorta y se despliega al tocarlo',
        (tester) async {
      await tester.pumpWidget(app(const CommentTile(
          comment: Comment(id: 'a', author: '@ana', text: _long))));
      Text text() => tester.widget<Text>(find.text(_long));
      expect(text().maxLines, CommentTile.collapsedLines);
      await tester.tap(find.text(_long));
      await tester.pump();
      expect(text().maxLines, isNull);
    });
  });

  group('CommentsCard', () {
    testWidgets(
        'muestra el contador y el primer comentario, y avisa al tocarla',
        (tester) async {
      var taps = 0;
      await tester.pumpWidget(app(CommentsCard(
        countText: '2,4 M',
        first:
            const Comment(id: 'a', author: '@ana', text: 'Primer comentario'),
        onTap: () => taps++,
      )));
      expect(find.text('Comentarios'), findsOneWidget);
      expect(find.text('2,4 M'), findsOneWidget);
      expect(find.text('Primer comentario'), findsOneWidget);
      await tester.tap(find.byType(CommentsCard));
      expect(taps, 1);
    });

    testWidgets('mientras llega el primer comentario solo muestra el título',
        (tester) async {
      await tester.pumpWidget(
          app(CommentsCard(countText: null, first: null, onTap: () {})));
      expect(find.text('Comentarios'), findsOneWidget);
      expect(find.byType(CommentAvatar), findsNothing);
    });
  });

  group('hoja de comentarios', () {
    late FakeVideoDetailsEngine details;
    late FakeCommentsEngine engine;
    late CommentsController comments;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      details = FakeVideoDetailsEngine()
        ..byId['aaaaaaaaaaa'] = const VideoDetails(
            channel: ChannelInfo(id: 'UC1', name: 'Canal'),
            commentsToken: 'T1',
            commentsCountText: '2,4 M');
      engine = FakeCommentsEngine();
      final player = PlayerController(engine: FakePlayerEngine());
      final nowPlaying = NowPlayingController(
        player: player,
        downloads: DownloadController(
            engine: FakeMediaEngine(), folders: DownloadFoldersController()),
        history: WatchHistoryController(store: FakeWatchHistoryStore()),
      );
      comments = CommentsController(
          engine: engine,
          details:
              VideoDetailsController(engine: details, nowPlaying: nowPlaying),
          player: player);
      engine.pages['T1'] = const CommentsPage(comments: [
        Comment(id: 'a', author: '@ana', text: 'Uno'),
        Comment(id: 'b', author: '@beto', text: 'Dos'),
      ]);
      await nowPlaying.open(video('aaaaaaaaaaa'));
      await Future<void>.delayed(Duration.zero);
      await comments.ensureLoaded();
    });

    Future<void> openSheet(WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
              body: TextButton(
                  onPressed: () => showCommentsSheet(context, comments),
                  child: const Text('abrir'))),
        ),
      ));
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
    }

    testWidgets('lista los comentarios con el título y el contador',
        (tester) async {
      await openSheet(tester);
      expect(find.text('Comentarios'), findsOneWidget);
      expect(find.text('2,4 M'), findsOneWidget);
      expect(find.text('Uno'), findsOneWidget);
      expect(find.text('Dos'), findsOneWidget);
    });

    testWidgets('el botón de cerrar cierra la hoja', (tester) async {
      await openSheet(tester);
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      expect(find.text('Uno'), findsNothing);
    });
  });
}
