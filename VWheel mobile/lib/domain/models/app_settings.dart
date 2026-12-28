import '../enums/connection_mode.dart';
import '../enums/sensor_mode.dart';

class AppSettings {
  const AppSettings({
    this.language = 'en',
    this.connectionMode = ConnectionMode.auto,
    this.activeSlot = 1,
    this.sensorMode = SensorMode.fusion,
  });

  final String language;
  final ConnectionMode connectionMode;
  final int activeSlot;
  final SensorMode sensorMode;

  AppSettings copyWith({
    String? language,
    ConnectionMode? connectionMode,
    int? activeSlot,
    SensorMode? sensorMode,
  }) {
    return AppSettings(
      language: language ?? this.language,
      connectionMode: connectionMode ?? this.connectionMode,
      activeSlot: activeSlot ?? this.activeSlot,
      sensorMode: sensorMode ?? this.sensorMode,
    );
  }
}
