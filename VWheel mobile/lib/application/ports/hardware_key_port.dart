import '../../domain/enums/launch_trigger_key.dart';

abstract class HardwareKeyPort {
  Future<void> startListening({
    required LaunchTriggerKey captureKey,
    required void Function(bool isPressed) onTriggerChanged,
  });

  Future<void> updateCaptureKey(LaunchTriggerKey captureKey);

  Future<void> stopListening();
}
