class HapticPulse {
  const HapticPulse({
    required this.durationMs,
    required this.amplitude,
    required this.cooldownMs,
  });

  final int durationMs;
  final int amplitude;
  final int cooldownMs;
}

abstract class HapticPulseStrategy {
  HapticPulse? evaluate({required int intensity, required int nowMs});

  void reset();
}

class AdaptivePhoneHapticStrategy implements HapticPulseStrategy {
  int _busyUntilMs = 0;
  int _lastTriggerMs = 0;
  int _activeIntensity = 0;

  @override
  HapticPulse? evaluate({required int intensity, required int nowMs}) {
    if (intensity <= 0) return null;

    if (nowMs < _busyUntilMs) {
      final isMajorImpactOverride = intensity >= _activeIntensity + 70 &&
          intensity >= 160 &&
          (nowMs - _lastTriggerMs) >= 35;
      if (!isMajorImpactOverride) {
        return null;
      }
    }

    final HapticPulse pulse;
    if (intensity < 80) {
      pulse = HapticPulse(
        durationMs: 20,
        amplitude: intensity.clamp(20, 255),
        cooldownMs: 55,
      );
    } else if (intensity < 180) {
      pulse = HapticPulse(
        durationMs: 40,
        amplitude: intensity.clamp(80, 255),
        cooldownMs: 75,
      );
    } else {
      pulse = const HapticPulse(
        durationMs: 95,
        amplitude: 255,
        cooldownMs: 140,
      );
    }

    _lastTriggerMs = nowMs;
    _busyUntilMs = nowMs + pulse.cooldownMs;
    _activeIntensity = intensity;
    return pulse;
  }

  @override
  void reset() {
    _busyUntilMs = 0;
    _lastTriggerMs = 0;
    _activeIntensity = 0;
  }
}
