import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

import '../../../application/ports/haptics_port.dart';
import '../../../domain/enums/haptic_source.dart';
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
  void triggerFfb(
    int intensity, {
    HapticSource source = HapticSource.directInputConstant,
    int durationMs = 0,
  }) {
    final isImpact = source == HapticSource.impact;
    if (_inFlight && !isImpact) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final pulse = _pulseStrategy.evaluate(
      intensity: intensity,
      nowMs: nowMs,
      source: source,
      requestedDurationMs: durationMs,
    );
    if (pulse == null) return;

    if (_hasCustomVibration) {
      if (isImpact && _inFlight) {
        _triggerFallbackImpact(intensity, source);
        return;
      }

      _inFlight = true;
      Vibration.vibrate(
        duration: pulse.durationMs,
        amplitude: pulse.amplitude,
      ).catchError((Object _) {
        _triggerFallbackImpact(intensity, source);
      }).whenComplete(() {
        _inFlight = false;
      });
    } else {
      _triggerFallbackImpact(intensity, source);
    }
  }

  void _triggerFallbackImpact(int intensity, HapticSource source) {
    if (source == HapticSource.impact || intensity > 180) {
      HapticFeedback.heavyImpact();
    } else if (source == HapticSource.kerb ||
        source == HapticSource.gearShift ||
        intensity > 90) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }
  }
}
