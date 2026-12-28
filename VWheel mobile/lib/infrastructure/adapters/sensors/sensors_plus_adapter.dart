import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../../application/ports/sensor_source_port.dart';
import '../../../domain/enums/sensor_mode.dart';

class SensorsPlusAdapter implements SensorSourcePort {
  static const Duration _samplingPeriod = Duration(milliseconds: 10);

  StreamSubscription<AccelerometerEvent>? _accelSub;
  StreamSubscription<GyroscopeEvent>? _gyroSub;
  DateTime _lastGyroTime = DateTime.now();

  @override
  void start({
    required SensorMode mode,
    required void Function(double x, double y, double z) onAccelerometer,
    required void Function(double zRateRadPerSec, double dtSeconds) onGyroscope,
  }) {
    stop();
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
    _accelSub?.cancel();
    _accelSub = null;
    _gyroSub?.cancel();
    _gyroSub = null;
  }
}
