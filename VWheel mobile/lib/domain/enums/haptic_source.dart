enum HapticSource {
  directInputConstant(0),
  directInputPeriodic(1),
  abs(2),
  tractionControl(3),
  kerb(4),
  gearShift(5),
  revLimiter(6),
  impact(7);

  const HapticSource(this.code);
  final int code;

  static HapticSource fromCode(int code) {
    return switch (code) {
      0 => HapticSource.directInputConstant,
      1 => HapticSource.directInputPeriodic,
      2 => HapticSource.abs,
      3 => HapticSource.tractionControl,
      4 => HapticSource.kerb,
      5 => HapticSource.gearShift,
      6 => HapticSource.revLimiter,
      7 => HapticSource.impact,
      _ => HapticSource.directInputConstant,
    };
  }
}
