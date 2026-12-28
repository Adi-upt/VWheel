import '../enums/sensor_mode.dart';

class AppSettings {
  const AppSettings({
    this.language = 'en',
    this.isUsbMode = false,
    this.activeSlot = 1,
    this.sensorMode = SensorMode.fusion,
  });

  final String language;
  final bool isUsbMode;
  final int activeSlot;
  final SensorMode sensorMode;

  AppSettings copyWith({
    String? language,
    bool? isUsbMode,
    int? activeSlot,
    SensorMode? sensorMode,
  }) {
    return AppSettings(
      language: language ?? this.language,
      isUsbMode: isUsbMode ?? this.isUsbMode,
      activeSlot: activeSlot ?? this.activeSlot,
      sensorMode: sensorMode ?? this.sensorMode,
    );
  }
}
