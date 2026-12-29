import 'package:flutter/services.dart';

import '../../../application/ports/device_display_port.dart';

class MethodChannelDisplayAdapter implements DeviceDisplayPort {
  static const MethodChannel _channel = MethodChannel('vwheel/device');

  @override
  Future<void> setKeepScreenOn(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setKeepScreenOn', enabled);
    } on MissingPluginException {
      // Ignore on unsupported platforms or widget tests.
    } on PlatformException {
      // Ignore platform channel errors.
    }
  }
}
