import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

import '../../../application/ports/haptics_port.dart';
import '../../../domain/strategies/haptic_pulse_strategy.dart';

class VibrationHapticsAdapter implements HapticsPort {
  VibrationHapticsAdapter({HapticPulseStrategy? pulseStrategy})
      : _pulseStrategy = pulseStrategy ?? AdaptivePhoneHapticStrategy();

  final HapticPulseStrategy _pulseStrategy;
  bool _hasCustomVibration = false;
  bool _inFlight = false;

  @override
  Future<void> initialize() async {
    _inFlight = false;
    _pulseStrategy.reset();
    try {
      _hasCustomVibration = await Vibration.hasCustomVibrationsSupport();
    } catch (_) {
      _hasCustomVibration = false;
    }
  }

  @override
  void triggerFfb(int intensity) {
    if (_inFlight) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final pulse = _pulseStrategy.evaluate(intensity: intensity, nowMs: nowMs);
    if (pulse == null) return;

    if (_hasCustomVibration) {
      _inFlight = true;
      Vibration.vibrate(
        duration: pulse.durationMs,
        amplitude: pulse.amplitude,
      ).catchError((Object _) {
        _triggerFallbackImpact(intensity);
      }).whenComplete(() {
        _inFlight = false;
      });
    } else {
      _triggerFallbackImpact(intensity);
    }
  }

  void _triggerFallbackImpact(int intensity) {
    if (intensity > 180) {
      HapticFeedback.heavyImpact();
    } else if (intensity > 90) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }
  }
}
