import '../../domain/enums/sensor_mode.dart';

abstract class SensorSourcePort {
  void start({
    required SensorMode mode,
    required void Function(double x, double y, double z) onAccelerometer,
    required void Function(double zRateRadPerSec, double dtSeconds) onGyroscope,
    void Function(double x, double y, double z, double w)? onQuaternion,
    void Function()? onQuaternionUnavailable,
  });

  void stop();
}
