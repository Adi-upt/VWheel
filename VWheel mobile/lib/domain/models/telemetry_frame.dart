class TelemetryFrame {
  const TelemetryFrame({
    this.rpm = 0,
    this.maxRpm = 0,
    this.upshiftRpm = 0,
    this.speedKmh = 0.0,
    this.gear = 0,
    this.fuelPercent = 0,
    this.statusFlags = 0,
    this.lapDeltaMs = 0,
    this.tireTempC = const [0, 0, 0, 0],
    this.tireWearPct = const [0, 0, 0, 0],
  });

  static const int flagPitLimiter = 1 << 0;
  static const int flagAbsActive = 1 << 1;
  static const int flagTcActive = 1 << 2;
  static const int flagDrsAvailable = 1 << 3;
  static const int flagDrsActive = 1 << 4;
  static const int flagYellow = 1 << 5;
  static const int flagBlue = 1 << 6;
  static const int flagGreen = 1 << 7;
  static const int flagCheckered = 1 << 8;
  static const int flagBlack = 1 << 9;
  static const int flagInMenusOrPaused = 1 << 10;

  final int rpm;
  final int maxRpm;
  final int upshiftRpm;
  final double speedKmh;
  final int gear;
  final int fuelPercent;
  final int statusFlags;
  final int lapDeltaMs;
  final List<int> tireTempC;
  final List<int> tireWearPct;

  String get gearLabel {
    if (gear < 0) return 'R';
    if (gear == 0) return 'N';
    return gear.toString();
  }

  double get shiftLightRatio {
    final target = upshiftRpm > 0 ? upshiftRpm : maxRpm;
    if (target <= 0) return 0.0;
    final ratio = rpm / target;
    if (ratio <= 0.40) return 0.0;
    return ((ratio - 0.40) / 0.60).clamp(0.0, 1.0);
  }

  int litLeds({int count = 15}) {
    if (isRedlineFlash) return count;
    return (shiftLightRatio * count).round().clamp(0, count);
  }

  bool get isRedlineFlash {
    if (upshiftRpm > 0 && rpm >= upshiftRpm) return true;
    return maxRpm > 0 && (rpm / maxRpm) >= 0.98;
  }

  bool get pitLimiter => (statusFlags & flagPitLimiter) != 0;
  bool get absActive => (statusFlags & flagAbsActive) != 0;
  bool get tcActive => (statusFlags & flagTcActive) != 0;
  bool get drsAvailable => (statusFlags & flagDrsAvailable) != 0;
  bool get drsActive => (statusFlags & flagDrsActive) != 0;
  bool get yellowFlag => (statusFlags & flagYellow) != 0;
  bool get blueFlag => (statusFlags & flagBlue) != 0;
  bool get inMenusOrPaused => (statusFlags & flagInMenusOrPaused) != 0;
}
