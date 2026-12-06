import 'package:flutter/services.dart';

import '../domain/models/share_target.dart';
import '../domain/ports/share_port.dart';

/// Compartir en Android: lo gestiona `MainActivity.kt` con `ShareTargets.kt`.
class NativeShare implements IShare {
  static const MethodChannel _channel = MethodChannel('io.github.jesusc1755.argos/share');

  @override
  Future<List<ShareTarget>> targets() async {
    final raw = await _channel.invokeListMethod<Map>('targets') ?? const [];
    return [
      for (final target in raw)
        ShareTarget(id: target['id'] as String, label: target['label'] as String, icon: target['icon'] as Uint8List),
    ];
  }

  @override
  Future<void> shareTo(ShareTarget target, String text, {String? subject}) =>
      _channel.invokeMethod('shareTo', {'id': target.id, 'text': text, 'subject': subject});

  @override
  Future<void> shareText(String text, {String? subject}) =>
      _channel.invokeMethod('shareText', {'text': text, 'subject': subject});
}
