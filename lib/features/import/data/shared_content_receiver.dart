import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'shared_content.dart';

class SharedContentReceiver {
  SharedContentReceiver({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _methodChannel = methodChannel ?? const MethodChannel(_methodName),
        _eventChannel = eventChannel ?? const EventChannel(_eventName);

  static const _methodName = 'com.appfood.app_food/share';
  static const _eventName = 'com.appfood.app_food/share_events';

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;

  Stream<SharedContent>? _cachedStream;

  bool get isSupported => !kIsWeb && Platform.isAndroid;

  Future<SharedContent?> takeInitial() async {
    if (!isSupported) return null;
    final data = await _methodChannel.invokeMapMethod<String, dynamic>(
      'getInitialShare',
    );
    if (data == null || data.isEmpty) return null;
    return SharedContent.fromMap(data);
  }

  Stream<SharedContent> get stream {
    if (!isSupported) return const Stream.empty();
    return _cachedStream ??= _eventChannel.receiveBroadcastStream().map((event) {
      final map = Map<String, dynamic>.from(event as Map);
      return SharedContent.fromMap(map);
    });
  }
}
