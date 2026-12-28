class WheelInputState {
  const WheelInputState({
    this.sequence = 0,
    this.steeringAngle = 0.0,
    this.throttle = 0,
    this.brake = 0,
    this.clutch = 0,
    this.handbrake = 0,
    this.buttons = 0,
  });

  final int sequence;
  final double steeringAngle;
  final int throttle;
  final int brake;
  final int clutch;
  final int handbrake;
  final int buttons;
}
