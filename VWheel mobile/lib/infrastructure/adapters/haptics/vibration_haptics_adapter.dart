import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

import '../../../application/ports/haptics_port.dart';

class VibrationHapticsAdapter implements HapticsPort {
  bool _hasCustomVibration = false;
  int _lastVibrationTimeMs = 0;

  @override
  Future<void> initialize() async {
    try {
      _hasCustomVibration = await Vibration.hasCustomVibrationsSupport();
    } catch (_) {
      _hasCustomVibration = false;
    }
  }

  @override
  void triggerFfb(int intensity) {
    if (intensity <= 0) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastVibrationTimeMs < 15) return;

    if (_hasCustomVibration) {
      int duration;
      int amplitude = intensity.clamp(1, 255);

      if (intensity < 80) {
        duration = 15;
      } else if (intensity < 180) {
        duration = 45;
      } else {
        duration = 120;
        amplitude = 255;
      }

      Vibration.vibrate(duration: duration, amplitude: amplitude);
    } else {
      if (intensity > 180) {
        HapticFeedback.heavyImpact();
      } else if (intensity > 90) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.lightImpact();
      }
    }

    _lastVibrationTimeMs = now;
  }
}
