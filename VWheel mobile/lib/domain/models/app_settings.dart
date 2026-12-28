import '../enums/connection_mode.dart';
import '../enums/sensor_mode.dart';

class AppSettings {
  const AppSettings({
    this.language = 'en',
    this.connectionMode = ConnectionMode.auto,
    this.activeSlot = 1,
    this.sensorMode = SensorMode.gameRotation3d,
    this.maxRotationDegrees = 360.0,
    this.invertSteering = false,
  });

  final String language;
  final ConnectionMode connectionMode;
  final int activeSlot;
  final SensorMode sensorMode;
  final double maxRotationDegrees;
  final bool invertSteering;

  AppSettings copyWith({
    String? language,
    ConnectionMode? connectionMode,
    int? activeSlot,
    SensorMode? sensorMode,
    double? maxRotationDegrees,
    bool? invertSteering,
  }) {
    return AppSettings(
      language: language ?? this.language,
      connectionMode: connectionMode ?? this.connectionMode,
      activeSlot: activeSlot ?? this.activeSlot,
      sensorMode: sensorMode ?? this.sensorMode,
      maxRotationDegrees: maxRotationDegrees ?? this.maxRotationDegrees,
      invertSteering: invertSteering ?? this.invertSteering,
    );
  }
}
