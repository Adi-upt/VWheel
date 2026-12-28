import 'dart:typed_data';

import '../../domain/enums/sensor_mode.dart';
import '../../domain/models/vwheel_element.dart';
import '../../domain/models/wheel_input_state.dart';
import '../../domain/strategies/steering_strategy.dart';
import '../ports/haptics_port.dart';
import '../ports/sensor_source_port.dart';
import '../ports/storage_port.dart';
import '../ports/transport_port.dart';
import '../protocol/vwheel_packet_codec.dart';

class DrivingSessionService {
  DrivingSessionService({
    required StoragePort storage,
    required TransportPort transport,
    required SensorSourcePort sensors,
    required HapticsPort haptics,
  })  : _storage = storage,
        _transport = transport,
        _sensors = sensors,
        _haptics = haptics;

  final StoragePort _storage;
  final TransportPort _transport;
  final SensorSourcePort _sensors;
  final HapticsPort _haptics;

  final Stopwatch _networkThrottle = Stopwatch()..start();
  SteeringStrategy _steeringStrategy = ComplementaryFusionStrategy();

  double _currentAngle = 0.0;
  int _buttonsState = 0;
  int _throttleVal = 0;
  int _brakeVal = 0;
  int _clutchVal = 0;

  double _lastSentAngle = 0.0;
  int _lastSentButtons = 0;
  int _lastSentThrottle = 0;
  int _lastSentBrake = 0;
  int _lastSentClutch = 0;

  Future<List<VWheelElement>> start(String targetIp) async {
    final settings = await _storage.loadSettings();
    final elements = await _storage.loadLayout(settings.activeSlot);

    _steeringStrategy = switch (settings.sensorMode) {
      SensorMode.accelerometer => AccelerometerSteeringStrategy(),
      SensorMode.gyroscope => GyroscopeSteeringStrategy(),
      SensorMode.fusion => ComplementaryFusionStrategy(),
    };

    await _haptics.initialize();
    await _transport.connect(targetIp, _handleInboundPacket);

    _sensors.start(
      mode: settings.sensorMode,
      onAccelerometer: (x, y, z) {
        _currentAngle = _steeringStrategy.computeFromAccelerometer(x, y, z);
        if (settings.sensorMode == SensorMode.accelerometer) {
          _attemptSend();
        }
      },
      onGyroscope: (zRate, dtSeconds) {
        _currentAngle =
            _steeringStrategy.computeFromGyroscope(zRate, dtSeconds);
        _attemptSend();
      },
    );

    return elements;
  }

  void setButton(int bindIndex, bool isPressed) {
    if (bindIndex < 0 || bindIndex >= 32) return;
    if (isPressed) {
      _buttonsState |= (1 << bindIndex);
    } else {
      _buttonsState &= ~(1 << bindIndex);
    }
    _attemptSend();
  }

  void setAxisPercent(int bindIndex, double percent) {
    final value = (percent.clamp(0.0, 1.0) * 32767).toInt();
    if (bindIndex == 100) _throttleVal = value;
    if (bindIndex == 101) _brakeVal = value;
    if (bindIndex == 102) _clutchVal = value;
    _attemptSend();
  }

  void releaseAxis(int bindIndex) {
    if (bindIndex == 100) _throttleVal = 0;
    if (bindIndex == 101) _brakeVal = 0;
    if (bindIndex == 102) _clutchVal = 0;
    _attemptSend();
  }

  void dispose() {
    _sensors.stop();
    _transport.disconnect();
  }

  void _handleInboundPacket(Uint8List data) {
    final intensity = VWheelPacketCodec.decodeFfbIntensityV1(data);
    if (intensity != null && intensity > 0) {
      _haptics.triggerFfb(intensity);
    }
  }

  void _attemptSend() {
    final angleChanged = (_currentAngle - _lastSentAngle).abs() > 0.15;
    final buttonsChanged = _buttonsState != _lastSentButtons;
    final pedalsChanged = _throttleVal != _lastSentThrottle ||
        _brakeVal != _lastSentBrake ||
        _clutchVal != _lastSentClutch;

    if (!(angleChanged || buttonsChanged || pedalsChanged)) return;
    if (_networkThrottle.elapsedMilliseconds < 4) return;

    final packet = VWheelPacketCodec.encodeInputV1(
      WheelInputState(
        steeringAngle: _currentAngle,
        throttle: _throttleVal,
        brake: _brakeVal,
        clutch: _clutchVal,
        buttons: _buttonsState,
      ),
    );
    _transport.send(packet);

    _lastSentAngle = _currentAngle;
    _lastSentButtons = _buttonsState;
    _lastSentThrottle = _throttleVal;
    _lastSentBrake = _brakeVal;
    _lastSentClutch = _clutchVal;
    _networkThrottle.reset();
  }
}
