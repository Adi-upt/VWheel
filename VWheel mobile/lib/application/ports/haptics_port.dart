import '../../domain/enums/haptic_source.dart';

abstract class HapticsPort {
  Future<void> initialize();

  void triggerFfb(
    int intensity, {
    HapticSource source = HapticSource.directInputConstant,
    int durationMs = 0,
  });
}
