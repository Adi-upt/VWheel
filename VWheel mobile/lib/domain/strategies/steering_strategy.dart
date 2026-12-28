import 'dart:math';

abstract class SteeringStrategy {
  double computeFromAccelerometer(double x, double y, double z);

  double computeFromGyroscope(double zRateRadPerSec, double dtSeconds);

  double get currentAngle;

  void reset();
}

class AccelerometerSteeringStrategy implements SteeringStrategy {
  double _currentAngle = 0.0;

  @override
  double get currentAngle => _currentAngle;

  @override
  double computeFromAccelerometer(double x, double y, double z) {
    _currentAngle = (atan2(y, x) * (180.0 / pi)).clamp(-180.0, 180.0);
    return _currentAngle;
  }

  @override
  double computeFromGyroscope(double zRateRadPerSec, double dtSeconds) {
    return _currentAngle;
  }

  @override
  void reset() {
    _currentAngle = 0.0;
  }
}

class GyroscopeSteeringStrategy implements SteeringStrategy {
  double _currentAngle = 0.0;

  @override
  double get currentAngle => _currentAngle;

  @override
  double computeFromAccelerometer(double x, double y, double z) {
    return _currentAngle;
  }

  @override
  double computeFromGyroscope(double zRateRadPerSec, double dtSeconds) {
    final gyroDegPerSec = zRateRadPerSec * (180.0 / pi);
    _currentAngle = (_currentAngle + gyroDegPerSec * dtSeconds).clamp(-180.0, 180.0);
    return _currentAngle;
  }

  @override
  void reset() {
    _currentAngle = 0.0;
  }
}

class ComplementaryFusionStrategy implements SteeringStrategy {
  ComplementaryFusionStrategy({this.alpha = 0.85});

  final double alpha;
  double _accelAngle = 0.0;
  double _currentAngle = 0.0;

  @override
  double get currentAngle => _currentAngle;

  @override
  double computeFromAccelerometer(double x, double y, double z) {
    _accelAngle = (atan2(y, x) * (180.0 / pi)).clamp(-180.0, 180.0);
    return _currentAngle;
  }

  @override
  double computeFromGyroscope(double zRateRadPerSec, double dtSeconds) {
    final gyroDegPerSec = zRateRadPerSec * (180.0 / pi);
    _currentAngle = (alpha * (_currentAngle + gyroDegPerSec * dtSeconds) +
            (1.0 - alpha) * _accelAngle)
        .clamp(-180.0, 180.0);
    return _currentAngle;
  }

  @override
  void reset() {
    _accelAngle = 0.0;
    _currentAngle = 0.0;
  }
}
