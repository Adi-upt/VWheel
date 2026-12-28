import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../../application/ports/sensor_source_port.dart';
import '../../../domain/enums/sensor_mode.dart';

class SensorsPlusAdapter implements SensorSourcePort {
  static const Duration _samplingPeriod = Duration(milliseconds: 10);
  static const EventChannel _gameRotationChannel =
      EventChannel('vwheel/game_rotation');

  StreamSubscription<AccelerometerEvent>? _accelSub;
  StreamSubscription<GyroscopeEvent>? _gyroSub;
  StreamSubscription<dynamic>? _quaternionSub;
  DateTime _lastGyroTime = DateTime.now();

  @override
  void start({
    required SensorMode mode,
    required void Function(double x, double y, double z) onAccelerometer,
    required void Function(double zRateRadPerSec, double dtSeconds) onGyroscope,
    void Function(double x, double y, double z, double w)? onQuaternion,
    void Function()? onQuaternionUnavailable,
  }) {
    stop();
    _lastGyroTime = DateTime.now();

    if (mode == SensorMode.gameRotation3d) {
      _startQuaternion(
        onQuaternion: onQuaternion,
        onFallback: () {
          onQuaternionUnavailable?.call();
          _startMotionStreams(
            mode: SensorMode.fusion,
            onAccelerometer: onAccelerometer,
            onGyroscope: onGyroscope,
          );
        },
      );
      return;
    }

    _startMotionStreams(
      mode: mode,
      onAccelerometer: onAccelerometer,
      onGyroscope: onGyroscope,
    );
  }

  void _startQuaternion({
    required void Function(double x, double y, double z, double w)? onQuaternion,
    required void Function() onFallback,
  }) {
    try {
      _quaternionSub = _gameRotationChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          if (event is List && event.length >= 4) {
            onQuaternion?.call(
              (event[0] as num).toDouble(),
              (event[1] as num).toDouble(),
              (event[2] as num).toDouble(),
              (event[3] as num).toDouble(),
            );
          }
        },
        onError: (Object e) {
          debugPrint('Game rotation vector unavailable, falling back: $e');
          _quaternionSub?.cancel();
          _quaternionSub = null;
          onFallback();
        },
      );
    } on MissingPluginException {
      onFallback();
    } on PlatformException {
      onFallback();
    }
  }

  void _startMotionStreams({
    required SensorMode mode,
    required void Function(double x, double y, double z) onAccelerometer,
    required void Function(double zRateRadPerSec, double dtSeconds) onGyroscope,
  }) {
    _lastGyroTime = DateTime.now();

    if (mode == SensorMode.accelerometer || mode == SensorMode.fusion) {
      _accelSub = accelerometerEventStream(samplingPeriod: _samplingPeriod)
          .listen(
        (event) {
          onAccelerometer(event.x, event.y, event.z);
        },
        onError: (Object e) {
          debugPrint('Accelerometer error: $e');
        },
      );
    }

    if (mode == SensorMode.gyroscope || mode == SensorMode.fusion) {
      _gyroSub = gyroscopeEventStream(samplingPeriod: _samplingPeriod).listen(
        (event) {
          final now = DateTime.now();
          final rawDt = now.difference(_lastGyroTime).inMicroseconds / 1000000.0;
          _lastGyroTime = now;
          final dt = rawDt.clamp(0.0, 0.05);
          onGyroscope(event.z, dt);
        },
        onError: (Object e) {
          debugPrint('Gyroscope error: $e');
        },
      );
    }
  }

  @override
  void stop() {
    _quaternionSub?.cancel();
    _quaternionSub = null;
    _accelSub?.cancel();
    _accelSub = null;
    _gyroSub?.cancel();
    _gyroSub = null;
  }
}
