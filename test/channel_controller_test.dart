import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/domain/models/search_page.dart';
import 'package:argos/domain/models/video_summary.dart';
import 'package:argos/domain/ports/channel_engine_port.dart';
import 'package:argos/presentation/controllers/channel_controller.dart';
import 'package:flutter_test/flutter_test.dart';

VideoSummary _v(String id) => VideoSummary(id: id, title: id, channel: 'c', duration: const Duration(minutes: 1));

const _info = ChannelInfo(id: 'UC1', name: 'Canal');

class _FakeEngine implements IChannelEngine {
  Object? failure;
  ChannelInfo? moreWasGivenChannel;

  @override
  Future<ChannelPage> videos(String channelId) {
    if (failure != null) return Future.error(failure!);
    return Future.value(ChannelPage(info: _info, page: SearchPage(items: [_v('a')], nextToken: 'T2')));
  }

  @override
  Future<SearchPage> more(String token, ChannelInfo channel) {
    moreWasGivenChannel = channel;
    return Future.value(SearchPage(items: [_v('b')]));
  }
}

void main() {
  test('carga la cabecera con los videos y pagina con el canal ya cargado', () async {
    final engine = _FakeEngine();
    final controller = ChannelController(engine: engine, channelId: 'UC1');
    expect(controller.info, isNull);

    await controller.load();
    expect(controller.info?.name, 'Canal');
    expect(controller.items.map((v) => v.id), ['a']);
    expect(controller.hasMore, isTrue);

    await controller.loadMore();
    expect(controller.items.map((v) => v.id), ['a', 'b']);
    expect(engine.moreWasGivenChannel, _info);
    expect(controller.hasMore, isFalse);
  });

  test('si el canal no abre, muestra el error y se puede reintentar', () async {
    final engine = _FakeEngine()..failure = Exception('sin red');
    final controller = ChannelController(engine: engine, channelId: 'UC1');
    await controller.load();
    expect(controller.error, contains('sin red'));
    expect(controller.info, isNull);

    engine.failure = null;
    await controller.load();
    expect(controller.error, isNull);
    expect(controller.items, hasLength(1));
  });
}
