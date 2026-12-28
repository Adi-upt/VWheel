enum SensorMode {
  accelerometer(0),
  gyroscope(1),
  fusion(2),
  gameRotation3d(3);

  const SensorMode(this.code);
  final int code;

  static SensorMode fromCode(int code) {
    return switch (code) {
      0 => SensorMode.accelerometer,
      1 => SensorMode.gyroscope,
      2 => SensorMode.fusion,
      _ => SensorMode.gameRotation3d,
    };
  }
}
