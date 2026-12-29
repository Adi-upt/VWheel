import '../enums/haptic_source.dart';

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
  HapticPulse? evaluate({
    required int intensity,
    required int nowMs,
    HapticSource source = HapticSource.directInputConstant,
    int requestedDurationMs = 0,
  });

  void reset();
}

class AdaptivePhoneHapticStrategy implements HapticPulseStrategy {
  int _busyUntilMs = 0;
  int _lastTriggerMs = 0;
  int _activeIntensity = 0;
  int _activePriority = 0;

  @override
  HapticPulse? evaluate({
    required int intensity,
    required int nowMs,
    HapticSource source = HapticSource.directInputConstant,
    int requestedDurationMs = 0,
  }) {
    if (intensity <= 0) return null;

    final priority = _priorityOf(source);
    if (nowMs < _busyUntilMs) {
      final elapsed = nowMs - _lastTriggerMs;
      final isImpactOverride = source == HapticSource.impact && elapsed >= 15;
      final isHigherPriorityOverride =
          priority > _activePriority && elapsed >= 25;
      final isMajorIntensityOverride = intensity >= _activeIntensity + 70 &&
          intensity >= 160 &&
          elapsed >= 35;

      if (!isImpactOverride &&
          !isHigherPriorityOverride &&
          !isMajorIntensityOverride) {
        return null;
      }
    }

    final pulse = _buildPulse(
      intensity: intensity,
      source: source,
      requestedDurationMs: requestedDurationMs,
    );

    _lastTriggerMs = nowMs;
    _busyUntilMs = nowMs + pulse.cooldownMs;
    _activeIntensity = intensity;
    _activePriority = priority;
    return pulse;
  }

  HapticPulse _buildPulse({
    required int intensity,
    required HapticSource source,
    required int requestedDurationMs,
  }) {
    return switch (source) {
      HapticSource.impact => HapticPulse(
          durationMs:
              (requestedDurationMs > 0 ? requestedDurationMs : 120).clamp(80, 160),
          amplitude: intensity.clamp(190, 255),
          cooldownMs: 150,
        ),
      HapticSource.kerb => HapticPulse(
          durationMs:
              (requestedDurationMs > 0 ? requestedDurationMs : 34).clamp(24, 50),
          amplitude: intensity.clamp(70, 240),
          cooldownMs: 52,
        ),
      HapticSource.gearShift => HapticPulse(
          durationMs:
              (requestedDurationMs > 0 ? requestedDurationMs : 22).clamp(18, 30),
          amplitude: intensity.clamp(135, 225),
          cooldownMs: 45,
        ),
      HapticSource.abs => HapticPulse(
          durationMs:
              (requestedDurationMs > 0 ? requestedDurationMs : 22).clamp(16, 30),
          amplitude: intensity.clamp(95, 195),
          cooldownMs: 58,
        ),
      HapticSource.tractionControl => HapticPulse(
          durationMs:
              (requestedDurationMs > 0 ? requestedDurationMs : 18).clamp(14, 26),
          amplitude: intensity.clamp(65, 155),
          cooldownMs: 62,
        ),
      HapticSource.revLimiter => HapticPulse(
          durationMs:
              (requestedDurationMs > 0 ? requestedDurationMs : 20).clamp(15, 28),
          amplitude: intensity.clamp(90, 180),
          cooldownMs: 68,
        ),
      HapticSource.directInputConstant ||
      HapticSource.directInputPeriodic =>
        intensity < 80
            ? HapticPulse(
                durationMs: 20,
                amplitude: intensity.clamp(20, 255),
                cooldownMs: 55,
              )
            : intensity < 180
                ? HapticPulse(
                    durationMs: 40,
                    amplitude: intensity.clamp(80, 255),
                    cooldownMs: 75,
                  )
                : const HapticPulse(
                    durationMs: 95,
                    amplitude: 255,
                    cooldownMs: 140,
                  ),
    };
  }

  static int _priorityOf(HapticSource source) {
    return switch (source) {
      HapticSource.impact => 4,
      HapticSource.kerb || HapticSource.gearShift => 3,
      HapticSource.abs ||
      HapticSource.tractionControl ||
      HapticSource.revLimiter =>
        2,
      HapticSource.directInputConstant || HapticSource.directInputPeriodic => 1,
    };
  }

  @override
  void reset() {
    _busyUntilMs = 0;
    _lastTriggerMs = 0;
    _activeIntensity = 0;
    _activePriority = 0;
  }
}
