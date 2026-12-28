import 'dart:async';
import 'dart:typed_data';

import '../../domain/enums/connection_mode.dart';
import '../../domain/enums/haptic_source.dart';
import '../../domain/enums/launch_trigger_key.dart';
import '../../domain/enums/sensor_mode.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/telemetry_frame.dart';
import '../../domain/models/vwheel_element.dart';
import '../../domain/models/wheel_input_state.dart';
import '../../domain/states/launch_clutch_state.dart';
import '../../domain/strategies/clutch_strategy.dart';
import '../../domain/strategies/steering_strategy.dart';
import '../ports/device_display_port.dart';
import '../ports/haptics_port.dart';
import '../ports/hardware_key_port.dart';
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
    required DeviceDisplayPort display,
    required HardwareKeyPort hardwareKeys,
  })  : _storage = storage,
        _udpTransport = udpTransport,
        _tcpTransport = tcpTransport,
        _sensors = sensors,
        _haptics = haptics,
        _display = display,
        _hardwareKeys = hardwareKeys;

  final StoragePort _storage;
  final TransportPort _udpTransport;
  final TransportPort _tcpTransport;
  final SensorSourcePort _sensors;
  final HapticsPort _haptics;
  final DeviceDisplayPort _display;
  final HardwareKeyPort _hardwareKeys;

  TransportPort? _activeTransport;
  Timer? _heartbeatTimer;
  Timer? _launchTickTimer;
  final Stopwatch _sessionClock = Stopwatch();
  final Stopwatch _networkThrottle = Stopwatch()..start();
  SteeringStrategy _steeringStrategy = QuaternionSteeringStrategy();
  final ClutchStrategy _clutchStrategy = AutoBitePointClutchStrategy();
  AppSettings _currentSettings = const AppSettings();
  bool _disposed = false;
  bool _invertSteering = false;
  bool _hapticsEnabled = true;
  double _hapticGain = 1.0;
  double _maxRotationDegrees = 360.0;
  SensorMode _activeSensorMode = SensorMode.gameRotation3d;
  bool _lastCanRecenter = false;

  void Function(TelemetryFrame frame)? _onTelemetry;
  void Function(int pingMs)? _onPingUpdated;
  void Function(double angleDeg)? _onSteeringAngleChanged;
  void Function(bool canRecenter)? _onCanRecenterChanged;
  void Function(LaunchPhase phase, double clutchPercent)? _onLaunchStateChanged;

  AppSettings get currentSettings => _currentSettings;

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
    void Function(double angleDeg)? onSteeringAngleChanged,
    void Function(bool canRecenter)? onCanRecenterChanged,
    void Function(LaunchPhase phase, double clutchPercent)? onLaunchStateChanged,
  }) async {
    _disposed = false;
    _lastCanRecenter = false;
    _onTelemetry = onTelemetry;
    _onPingUpdated = onPingUpdated;
    _onSteeringAngleChanged = onSteeringAngleChanged;
    _onCanRecenterChanged = onCanRecenterChanged;
    _onLaunchStateChanged = onLaunchStateChanged;

    final settings = await _storage.loadSettings();
    if (_disposed) return [];

    final elements = await _storage.loadLayout(settings.activeSlot);
    if (_disposed) return [];

    _currentSettings = settings;
    _invertSteering = settings.invertSteering;
    _hapticsEnabled = settings.hapticsEnabled;
    _hapticGain = settings.hapticGain.clamp(0.4, 1.25);
    _maxRotationDegrees = settings.maxRotationDegrees;
    _activeSensorMode = settings.sensorMode;
    _clutchStrategy
      ..configure(
        bitePointPercent: settings.bitePointPercent,
        releaseDurationMs: settings.launchReleaseMs,
      )
      ..reset();

    _steeringStrategy = switch (settings.sensorMode) {
      SensorMode.accelerometer => AccelerometerSteeringStrategy(
          maxRotationDegrees: _maxRotationDegrees,
        ),
      SensorMode.gyroscope => GyroscopeSteeringStrategy(
          maxRotationDegrees: _maxRotationDegrees,
        ),
      SensorMode.fusion => ComplementaryFusionStrategy(
          maxRotationDegrees: _maxRotationDegrees,
        ),
      SensorMode.gameRotation3d => QuaternionSteeringStrategy(
          maxRotationDegrees: _maxRotationDegrees,
        ),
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

    await _display.setKeepScreenOn(true);
    if (_disposed) {
      await _display.setKeepScreenOn(false);
      transport.disconnect();
      return [];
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

    await _hardwareKeys.startListening(
      captureKey: settings.launchTriggerKey,
      onTriggerChanged: _handleLaunchTrigger,
    );
    if (_disposed) {
      await _hardwareKeys.stopListening();
      await _display.setKeepScreenOn(false);
      transport.disconnect();
      return [];
    }

    _onLaunchStateChanged?.call(
      _clutchStrategy.phase,
      _clutchStrategy.effectiveClutchPercent,
    );

    _sensors.start(
      mode: settings.sensorMode,
      onAccelerometer: (x, y, z) {
        final angle = _steeringStrategy.computeFromAccelerometer(x, y, z);
        _notifyRecenterAvailability();
        if (_activeSensorMode == SensorMode.accelerometer) {
          _applySteeringAngle(angle);
        }
      },
      onGyroscope: (zRate, dtSeconds) {
        final angle =
            _steeringStrategy.computeFromGyroscope(zRate, dtSeconds);
        _notifyRecenterAvailability();
        _applySteeringAngle(angle);
      },
      onQuaternion: (x, y, z, w) {
        final angle = _steeringStrategy.computeFromQuaternion(x, y, z, w);
        _notifyRecenterAvailability();
        _applySteeringAngle(angle);
      },
      onQuaternionUnavailable: () {
        _activeSensorMode = SensorMode.fusion;
        _steeringStrategy = ComplementaryFusionStrategy(
          maxRotationDegrees: _maxRotationDegrees,
        );
      },
    );

    return elements;
  }

  void _notifyRecenterAvailability() {
    final canRecenter = _steeringStrategy.isHorizontalLevel;
    if (canRecenter != _lastCanRecenter) {
      _lastCanRecenter = canRecenter;
      _onCanRecenterChanged?.call(canRecenter);
    }
  }

  void _applySteeringAngle(double rawAngle) {
    _currentAngle = _invertSteering ? -rawAngle : rawAngle;
    _onSteeringAngleChanged?.call(_currentAngle);
    _attemptSend();
  }

  bool recenterSteering() {
    final recentered = _steeringStrategy.recenter();
    if (!recentered) {
      return false;
    }

    _currentAngle = _invertSteering
        ? -_steeringStrategy.currentAngle
        : _steeringStrategy.currentAngle;
    _onSteeringAngleChanged?.call(_currentAngle);
    _attemptSend(force: true);
    if (_hapticsEnabled) {
      _haptics.triggerFfb(
        120,
        source: HapticSource.gearShift,
        durationMs: 20,
      );
    }
    return true;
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

  Future<void> updateLaunchConfig({
    LaunchTriggerKey? triggerKey,
    double? bitePointPercent,
    int? releaseMs,
  }) async {
    final nextKey = triggerKey ?? _currentSettings.launchTriggerKey;
    final nextBite =
        (bitePointPercent ?? _currentSettings.bitePointPercent).clamp(0.20, 0.85);
    final nextRelease =
        (releaseMs ?? _currentSettings.launchReleaseMs).clamp(200, 2000);
    final keyChanged = nextKey != _currentSettings.launchTriggerKey;

    _currentSettings = _currentSettings.copyWith(
      launchTriggerKey: nextKey,
      bitePointPercent: nextBite,
      launchReleaseMs: nextRelease,
    );
    _clutchStrategy.configure(
      bitePointPercent: nextBite,
      releaseDurationMs: nextRelease,
    );

    if (keyChanged && !_disposed) {
      await _hardwareKeys.updateCaptureKey(nextKey);
    }

    await _storage.saveSettings(_currentSettings);
    _onLaunchStateChanged?.call(
      _clutchStrategy.phase,
      _clutchStrategy.effectiveClutchPercent,
    );
  }

  void _handleLaunchTrigger(bool isPressed) {
    if (_disposed) return;

    final previousPhase = _clutchStrategy.phase;
    final effective = _clutchStrategy.onLaunchTriggerChanged(
      pressed: isPressed,
      nowMs: _sessionClock.elapsedMilliseconds,
    );
    _clutchVal = (effective * 32767).round().clamp(0, 32767);
    _onLaunchStateChanged?.call(_clutchStrategy.phase, effective);

    if (_hapticsEnabled &&
        _clutchStrategy.phase != previousPhase &&
        (_clutchStrategy.phase == LaunchPhase.armed ||
            _clutchStrategy.phase == LaunchPhase.biteHold)) {
      _haptics.triggerFfb(
        145,
        source: HapticSource.gearShift,
        durationMs: 22,
      );
    }

    if (_clutchStrategy.isSequenceActive) {
      _launchTickTimer ??= Timer.periodic(
        const Duration(milliseconds: 16),
        (_) => _tickLaunchSequence(),
      );
    } else {
      _launchTickTimer?.cancel();
      _launchTickTimer = null;
    }

    _attemptSend(force: true);
  }

  void _tickLaunchSequence() {
    if (_disposed || !_clutchStrategy.isSequenceActive) {
      _launchTickTimer?.cancel();
      _launchTickTimer = null;
      return;
    }

    final effective = _clutchStrategy.tick(_sessionClock.elapsedMilliseconds);
    _clutchVal = (effective * 32767).round().clamp(0, 32767);
    _onLaunchStateChanged?.call(_clutchStrategy.phase, effective);
    _attemptSend(force: _clutchStrategy.phase == LaunchPhase.idle);

    if (!_clutchStrategy.isSequenceActive) {
      _launchTickTimer?.cancel();
      _launchTickTimer = null;
    }
  }

  void setAxisPercent(int bindIndex, double percent) {
    final value = (percent.clamp(0.0, 1.0) * 32767).toInt();
    if (bindIndex == 100) _throttleVal = value;
    if (bindIndex == 101) _brakeVal = value;
    if (bindIndex == 102) {
      _clutchStrategy.setManualClutch(percent);
      _clutchVal =
          (_clutchStrategy.effectiveClutchPercent * 32767).round().clamp(0, 32767);
    }
    _attemptSend();
  }

  void releaseAxis(int bindIndex) {
    if (bindIndex == 100) _throttleVal = 0;
    if (bindIndex == 101) _brakeVal = 0;
    if (bindIndex == 102) {
      _clutchStrategy.setManualClutch(0.0);
      _clutchVal =
          (_clutchStrategy.effectiveClutchPercent * 32767).round().clamp(0, 32767);
    }
    _attemptSend();
  }

  void dispose() {
    _disposed = true;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _launchTickTimer?.cancel();
    _launchTickTimer = null;
    _clutchStrategy.reset();
    _sessionClock.stop();
    _sensors.stop();
    _activeTransport?.disconnect();
    _activeTransport = null;
    _onTelemetry = null;
    _onPingUpdated = null;
    _onSteeringAngleChanged = null;
    _onCanRecenterChanged = null;
    _onLaunchStateChanged = null;
    _lastCanRecenter = false;
    unawaited(_hardwareKeys.stopListening());
    unawaited(_display.setKeepScreenOn(false));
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
      case InboundHaptic(:final source, :final intensity, :final durationMs):
        if (_hapticsEnabled && intensity > 0) {
          final scaled = (intensity * _hapticGain).round().clamp(1, 255);
          _haptics.triggerFfb(
            scaled,
            source: HapticSource.fromCode(source),
            durationMs: durationMs,
          );
        }
      case InboundTelemetry(:final frame):
        _onTelemetry?.call(frame);
      case null:
        break;
    }
  }

  void _attemptSend({bool force = false}) {
    final transport = _activeTransport;
    if (_disposed || transport == null) return;

    if (!force) {
      final angleChanged = (_currentAngle - _lastSentAngle).abs() > 0.15;
      final buttonsChanged = _buttonsState != _lastSentButtons;
      final pedalsChanged = _throttleVal != _lastSentThrottle ||
          _brakeVal != _lastSentBrake ||
          _clutchVal != _lastSentClutch;

      if (!(angleChanged || buttonsChanged || pedalsChanged)) return;
      if (_networkThrottle.elapsedMilliseconds < 4) return;
    }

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
