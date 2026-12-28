import 'dart:async';
import 'dart:typed_data';

import '../../domain/enums/connection_mode.dart';
import '../../domain/enums/sensor_mode.dart';
import '../../domain/models/telemetry_frame.dart';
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
    required TransportPort udpTransport,
    required TransportPort tcpTransport,
    required SensorSourcePort sensors,
    required HapticsPort haptics,
  })  : _storage = storage,
        _udpTransport = udpTransport,
        _tcpTransport = tcpTransport,
        _sensors = sensors,
        _haptics = haptics;

  final StoragePort _storage;
  final TransportPort _udpTransport;
  final TransportPort _tcpTransport;
  final SensorSourcePort _sensors;
  final HapticsPort _haptics;

  TransportPort? _activeTransport;
  Timer? _heartbeatTimer;
  final Stopwatch _sessionClock = Stopwatch();
  final Stopwatch _networkThrottle = Stopwatch()..start();
  SteeringStrategy _steeringStrategy = ComplementaryFusionStrategy();
  bool _disposed = false;

  void Function(TelemetryFrame frame)? _onTelemetry;
  void Function(int pingMs)? _onPingUpdated;

  int _sequence = 0;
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

  Future<List<VWheelElement>> start({
    required String targetIp,
    required ConnectionMode connectionMode,
    void Function(TelemetryFrame frame)? onTelemetry,
    void Function(int pingMs)? onPingUpdated,
  }) async {
    _disposed = false;
    _onTelemetry = onTelemetry;
    _onPingUpdated = onPingUpdated;

    final settings = await _storage.loadSettings();
    if (_disposed) return [];

    final elements = await _storage.loadLayout(settings.activeSlot);
    if (_disposed) return [];

    _steeringStrategy = switch (settings.sensorMode) {
      SensorMode.accelerometer => AccelerometerSteeringStrategy(),
      SensorMode.gyroscope => GyroscopeSteeringStrategy(),
      SensorMode.fusion => ComplementaryFusionStrategy(),
    };

    // Strategy selection between USB ADB TCP and Wi-Fi/LAN UDP.
    final transport =
        connectionMode == ConnectionMode.usb ? _tcpTransport : _udpTransport;

    await _haptics.initialize();
    if (_disposed) return [];

    final connected = await transport.connect(targetIp, _handleInboundPacket);
    if (_disposed) {
      transport.disconnect();
      return [];
    }

    if (!connected) {
      return elements;
    }

    _activeTransport = transport;
    _sessionClock
      ..reset()
      ..start();
    _sendHeartbeat();
    _heartbeatTimer = Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => _sendHeartbeat(),
    );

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
    _disposed = true;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _sessionClock.stop();
    _sensors.stop();
    _activeTransport?.disconnect();
    _activeTransport = null;
    _onTelemetry = null;
    _onPingUpdated = null;
  }

  void _sendHeartbeat() {
    final transport = _activeTransport;
    if (_disposed || transport == null) return;
    final packet =
        VWheelPacketCodec.encodeHeartbeatV2(_sessionClock.elapsedMilliseconds);
    transport.send(packet);
  }

  void _handleInboundPacket(Uint8List data) {
    if (_disposed) return;
    final packet = VWheelPacketCodec.decodeInbound(data);
    switch (packet) {
      case InboundHeartbeat(:final timestampMs):
        final nowMs = _sessionClock.elapsedMilliseconds;
        final rtt = (nowMs - timestampMs).clamp(0, 9999);
        _onPingUpdated?.call(rtt);
      case InboundHaptic(:final intensity):
        if (intensity > 0) {
          _haptics.triggerFfb(intensity);
        }
      case InboundTelemetry(:final frame):
        _onTelemetry?.call(frame);
      case null:
        break;
    }
  }

  void _attemptSend() {
    final transport = _activeTransport;
    if (_disposed || transport == null) return;

    final angleChanged = (_currentAngle - _lastSentAngle).abs() > 0.15;
    final buttonsChanged = _buttonsState != _lastSentButtons;
    final pedalsChanged = _throttleVal != _lastSentThrottle ||
        _brakeVal != _lastSentBrake ||
        _clutchVal != _lastSentClutch;

    if (!(angleChanged || buttonsChanged || pedalsChanged)) return;
    if (_networkThrottle.elapsedMilliseconds < 4) return;

    _sequence = (_sequence + 1) & 0xFFFFFFFF;
    final packet = VWheelPacketCodec.encodeInputV2(
      WheelInputState(
        sequence: _sequence,
        steeringAngle: _currentAngle,
        throttle: _throttleVal,
        brake: _brakeVal,
        clutch: _clutchVal,
        buttons: _buttonsState,
      ),
    );
    transport.send(packet);

    _lastSentAngle = _currentAngle;
    _lastSentButtons = _buttonsState;
    _lastSentThrottle = _throttleVal;
    _lastSentBrake = _brakeVal;
    _lastSentClutch = _clutchVal;
    _networkThrottle.reset();
  }
}
