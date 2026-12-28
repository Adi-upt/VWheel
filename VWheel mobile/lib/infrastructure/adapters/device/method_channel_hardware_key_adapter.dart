import 'dart:async';

import 'package:flutter/services.dart';

import '../../../application/ports/hardware_key_port.dart';
import '../../../domain/enums/launch_trigger_key.dart';

class MethodChannelHardwareKeyAdapter implements HardwareKeyPort {
  static const MethodChannel _deviceChannel = MethodChannel('vwheel/device');
  static const EventChannel _keysChannel =
      EventChannel('vwheel/hardware_keys');

  StreamSubscription<dynamic>? _subscription;
  LaunchTriggerKey _captureKey = LaunchTriggerKey.none;
  void Function(bool isPressed)? _onTriggerChanged;

  @override
  Future<void> startListening({
    required LaunchTriggerKey captureKey,
    required void Function(bool isPressed) onTriggerChanged,
  }) async {
    _onTriggerChanged = onTriggerChanged;
    await updateCaptureKey(captureKey);
  }

  @override
  Future<void> updateCaptureKey(LaunchTriggerKey captureKey) async {
    _captureKey = captureKey;
    if (captureKey == LaunchTriggerKey.none) {
      await _subscription?.cancel();
      _subscription = null;
      await _sendCapturedKey('none');
      return;
    }

    await _sendCapturedKey(captureKey.code);
    if (_subscription != null) return;

    try {
      _subscription = _keysChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          if (event is Map && event['key'] == _captureKey.code) {
            final pressed = event['pressed'] == true;
            _onTriggerChanged?.call(pressed);
          }
        },
        onError: (Object _) {
          // Ignore platform stream errors cleanly.
        },
      );
    } on MissingPluginException {
      // Ignore on unsupported platforms or widget tests.
    } on PlatformException {
      // Ignore platform channel errors.
    }
  }

  @override
  Future<void> stopListening() async {
    _onTriggerChanged = null;
    _captureKey = LaunchTriggerKey.none;
    await _subscription?.cancel();
    _subscription = null;
    await _sendCapturedKey('none');
  }

  Future<void> _sendCapturedKey(String keyCode) async {
    try {
      await _deviceChannel.invokeMethod<void>('setCapturedVolumeKey', keyCode);
    } on MissingPluginException {
      // Ignore on unsupported platforms or widget tests.
    } on PlatformException {
      // Ignore platform channel errors.
    }
  }
}
