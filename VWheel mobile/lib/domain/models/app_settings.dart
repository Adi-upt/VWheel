import '../enums/connection_mode.dart';
import '../enums/launch_trigger_key.dart';
import '../enums/sensor_mode.dart';

class AppSettings {
  const AppSettings({
    this.language = 'en',
    this.connectionMode = ConnectionMode.auto,
    this.activeSlot = 1,
    this.sensorMode = SensorMode.gameRotation3d,
    this.maxRotationDegrees = 360.0,
    this.invertSteering = false,
    this.hapticsEnabled = true,
    this.hapticGain = 1.0,
    this.launchTriggerKey = LaunchTriggerKey.volumeDown,
    this.bitePointPercent = 0.55,
    this.launchReleaseMs = 700,
  });

  final String language;
  final ConnectionMode connectionMode;
  final int activeSlot;
  final SensorMode sensorMode;
  final double maxRotationDegrees;
  final bool invertSteering;
  final bool hapticsEnabled;
  final double hapticGain;
  final LaunchTriggerKey launchTriggerKey;
  final double bitePointPercent;
  final int launchReleaseMs;

  AppSettings copyWith({
    String? language,
    ConnectionMode? connectionMode,
    int? activeSlot,
    SensorMode? sensorMode,
    double? maxRotationDegrees,
    bool? invertSteering,
    bool? hapticsEnabled,
    double? hapticGain,
    LaunchTriggerKey? launchTriggerKey,
    double? bitePointPercent,
    int? launchReleaseMs,
  }) {
    return AppSettings(
      language: language ?? this.language,
      connectionMode: connectionMode ?? this.connectionMode,
      activeSlot: activeSlot ?? this.activeSlot,
      sensorMode: sensorMode ?? this.sensorMode,
      maxRotationDegrees: maxRotationDegrees ?? this.maxRotationDegrees,
      invertSteering: invertSteering ?? this.invertSteering,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      hapticGain: hapticGain ?? this.hapticGain,
      launchTriggerKey: launchTriggerKey ?? this.launchTriggerKey,
      bitePointPercent: bitePointPercent ?? this.bitePointPercent,
      launchReleaseMs: launchReleaseMs ?? this.launchReleaseMs,
    );
  }
}
