import 'dart:math';

abstract class SteeringStrategy {
  double computeFromAccelerometer(double x, double y, double z);

  double computeFromGyroscope(double zRateRadPerSec, double dtSeconds);

  double computeFromQuaternion(double x, double y, double z, double w);

  double get currentAngle;

  void recenter();

  void reset();
}

double _wrapAngleDelta(double deltaDeg) {
  var delta = deltaDeg;
  while (delta > 180.0) {
    delta -= 360.0;
  }
  while (delta <= -180.0) {
    delta += 360.0;
  }
  return delta;
}

class AccelerometerSteeringStrategy implements SteeringStrategy {
  AccelerometerSteeringStrategy({double maxRotationDegrees = 360.0})
      : _halfLock = min(max(10.0, maxRotationDegrees / 2.0), 180.0);

  final double _halfLock;
  double _rawAngle = 0.0;
  double _zeroOffset = 0.0;
  double _currentAngle = 0.0;

  @override
  double get currentAngle => _currentAngle;

  @override
  double computeFromAccelerometer(double x, double y, double z) {
    _rawAngle = atan2(y, x) * (180.0 / pi);
    final delta = _wrapAngleDelta(_rawAngle - _zeroOffset);
    _currentAngle = delta.clamp(-_halfLock, _halfLock);
    return _currentAngle;
  }

  @override
  double computeFromGyroscope(double zRateRadPerSec, double dtSeconds) {
    return _currentAngle;
  }

  @override
  double computeFromQuaternion(double x, double y, double z, double w) {
    return _currentAngle;
  }

  @override
  void recenter() {
    _zeroOffset = _rawAngle;
    _currentAngle = 0.0;
  }

  @override
  void reset() {
    _rawAngle = 0.0;
    _zeroOffset = 0.0;
    _currentAngle = 0.0;
  }
}

class GyroscopeSteeringStrategy implements SteeringStrategy {
  GyroscopeSteeringStrategy({double maxRotationDegrees = 360.0})
      : _halfLock = max(10.0, maxRotationDegrees / 2.0);

  final double _halfLock;
  double _rawUnwrappedAngle = 0.0;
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
    _rawUnwrappedAngle =
        (_rawUnwrappedAngle + gyroDegPerSec * dtSeconds).clamp(-1440.0, 1440.0);
    _currentAngle = _rawUnwrappedAngle.clamp(-_halfLock, _halfLock);
    return _currentAngle;
  }

  @override
  double computeFromQuaternion(double x, double y, double z, double w) {
    return _currentAngle;
  }

  @override
  void recenter() {
    _rawUnwrappedAngle = 0.0;
    _currentAngle = 0.0;
  }

  @override
  void reset() {
    _rawUnwrappedAngle = 0.0;
    _currentAngle = 0.0;
  }
}

class ComplementaryFusionStrategy implements SteeringStrategy {
  ComplementaryFusionStrategy({
    this.alpha = 0.85,
    double maxRotationDegrees = 360.0,
  }) : _halfLock = min(max(10.0, maxRotationDegrees / 2.0), 180.0);

  final double alpha;
  final double _halfLock;
  double _rawAccelAngle = 0.0;
  double _zeroOffset = 0.0;
  double _accelAngle = 0.0;
  double _currentAngle = 0.0;

  @override
  double get currentAngle => _currentAngle;

  @override
  double computeFromAccelerometer(double x, double y, double z) {
    _rawAccelAngle = atan2(y, x) * (180.0 / pi);
    _accelAngle =
        _wrapAngleDelta(_rawAccelAngle - _zeroOffset).clamp(-_halfLock, _halfLock);
    return _currentAngle;
  }

  @override
  double computeFromGyroscope(double zRateRadPerSec, double dtSeconds) {
    final gyroDegPerSec = zRateRadPerSec * (180.0 / pi);
    _currentAngle = (alpha * (_currentAngle + gyroDegPerSec * dtSeconds) +
            (1.0 - alpha) * _accelAngle)
        .clamp(-_halfLock, _halfLock);
    return _currentAngle;
  }

  @override
  double computeFromQuaternion(double x, double y, double z, double w) {
    return _currentAngle;
  }

  @override
  void recenter() {
    _zeroOffset = _rawAccelAngle;
    _accelAngle = 0.0;
    _currentAngle = 0.0;
  }

  @override
  void reset() {
    _rawAccelAngle = 0.0;
    _zeroOffset = 0.0;
    _accelAngle = 0.0;
    _currentAngle = 0.0;
  }
}

class QuaternionSteeringStrategy implements SteeringStrategy {
  QuaternionSteeringStrategy({double maxRotationDegrees = 360.0})
      : _halfLock = max(10.0, maxRotationDegrees / 2.0);

  final double _halfLock;
  bool _hasReference = false;
  double _refX = 0.0;
  double _refY = 0.0;
  double _refZ = 0.0;
  double _refW = 1.0;

  bool _hasLastSample = false;
  double _lastX = 0.0;
  double _lastY = 0.0;
  double _lastZ = 0.0;
  double _lastW = 1.0;

  double _prevWrappedDeg = 0.0;
  double _rawUnwrappedDeg = 0.0;
  double _currentAngle = 0.0;

  @override
  double get currentAngle => _currentAngle;

  @override
  double computeFromAccelerometer(double x, double y, double z) {
    return _currentAngle;
  }

  @override
  double computeFromGyroscope(double zRateRadPerSec, double dtSeconds) {
    return _currentAngle;
  }

  @override
  double computeFromQuaternion(double x, double y, double z, double w) {
    if (!x.isFinite || !y.isFinite || !z.isFinite || !w.isFinite) {
      return _currentAngle;
    }

    final normSq = x * x + y * y + z * z + w * w;
    if (normSq < 1e-12) {
      return _currentAngle;
    }

    final invNorm = 1.0 / sqrt(normSq);
    final nx = x * invNorm;
    final ny = y * invNorm;
    final nz = z * invNorm;
    final nw = w * invNorm;

    _lastX = nx;
    _lastY = ny;
    _lastZ = nz;
    _lastW = nw;
    _hasLastSample = true;

    if (!_hasReference) {
      _refX = nx;
      _refY = ny;
      _refZ = nz;
      _refW = nw;
      _hasReference = true;
      _prevWrappedDeg = 0.0;
      _rawUnwrappedDeg = 0.0;
      _currentAngle = 0.0;
      return 0.0;
    }

    // Relative quaternion q_rel = q_ref^-1 * q (only z and w needed for Z swing-twist).
    var rz = _refW * nz - _refX * ny + _refY * nx - _refZ * nw;
    var rw = _refW * nw + _refX * nx + _refY * ny + _refZ * nz;

    // Handle quaternion double cover (-q == q).
    if (rw < 0.0) {
      rz = -rz;
      rw = -rw;
    }

    final wrappedDeg = 2.0 * atan2(rz, rw) * (180.0 / pi);
    var delta = wrappedDeg - _prevWrappedDeg;
    if (delta > 180.0) delta -= 360.0;
    if (delta < -180.0) delta += 360.0;

    _prevWrappedDeg = wrappedDeg;
    _rawUnwrappedDeg = (_rawUnwrappedDeg + delta).clamp(-1440.0, 1440.0);
    _currentAngle = _rawUnwrappedDeg.clamp(-_halfLock, _halfLock);
    return _currentAngle;
  }

  @override
  void recenter() {
    if (_hasLastSample) {
      _refX = _lastX;
      _refY = _lastY;
      _refZ = _lastZ;
      _refW = _lastW;
      _hasReference = true;
    } else {
      _hasReference = false;
    }
    _prevWrappedDeg = 0.0;
    _rawUnwrappedDeg = 0.0;
    _currentAngle = 0.0;
  }

  @override
  void reset() {
    _hasReference = false;
    _hasLastSample = false;
    _prevWrappedDeg = 0.0;
    _rawUnwrappedDeg = 0.0;
    _currentAngle = 0.0;
  }
}
