class TelemetryFrame {
  const TelemetryFrame({
    this.rpm = 0,
    this.maxRpm = 0,
    this.upshiftRpm = 0,
    this.speedKmh = 0.0,
    this.gear = 0,
    this.fuelPercent = 0,
    this.statusFlags = 0,
  });

  final int rpm;
  final int maxRpm;
  final int upshiftRpm;
  final double speedKmh;
  final int gear;
  final int fuelPercent;
  final int statusFlags;
}
