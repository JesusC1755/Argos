import 'package:flutter/foundation.dart';
import 'package:talker/talker.dart';

final talker = Talker(
  settings: TalkerSettings(
    maxHistoryItems: 500,
    useConsoleLogs: kDebugMode,
  ),
);
