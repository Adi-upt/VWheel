import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vwheel_mobile/application/ports/device_display_port.dart';
import 'package:vwheel_mobile/application/ports/discovery_port.dart';
import 'package:vwheel_mobile/application/ports/haptics_port.dart';
import 'package:vwheel_mobile/application/ports/hardware_key_port.dart';
import 'package:vwheel_mobile/application/ports/sensor_source_port.dart';
import 'package:vwheel_mobile/application/ports/storage_port.dart';
import 'package:vwheel_mobile/application/ports/transport_port.dart';
import 'package:vwheel_mobile/application/services/driving_session_service.dart';
import 'package:vwheel_mobile/application/services/localization_service.dart';
import 'package:vwheel_mobile/application/services/menu_session_service.dart';
import 'package:vwheel_mobile/domain/enums/connection_mode.dart';
import 'package:vwheel_mobile/domain/enums/haptic_source.dart';
import 'package:vwheel_mobile/domain/enums/launch_trigger_key.dart';
import 'package:vwheel_mobile/domain/enums/sensor_mode.dart';
import 'package:vwheel_mobile/domain/models/app_settings.dart';
import 'package:vwheel_mobile/domain/models/vwheel_element.dart';

class _DelayedStorage implements StoragePort {
  final Completer<AppSettings> settingsCompleter = Completer<AppSettings>();
  AppSettings? savedSettings;

  @override
  Future<AppSettings> loadSettings() => settingsCompleter.future;

  @override
  Future<void> saveSettings(AppSettings settings) async {
    savedSettings = settings;
  }

  @override
  Future<void> saveActiveSlot(int slot) async {}

  @override
  Future<List<VWheelElement>> loadLayout(int slot) async => [];

  @override
  Future<void> saveLayout(int slot, List<VWheelElement> elements) async {}
}

class _CountingDiscovery implements DiscoveryPort {
  int startCalls = 0;
  int stopCalls = 0;
  int probeCalls = 0;

  @override
  Future<void> start(void Function(String discoveredIp) onDiscovered) async {
    startCalls++;
  }

  @override
  Future<bool> probeUsbAdb() async {
    probeCalls++;
    return false;
  }

  @override
  void stop() {
    stopCalls++;
  }
}

class _CountingTransport implements TransportPort {
  int connectCalls = 0;
  int disconnectCalls = 0;
  int sendCalls = 0;

  @override
  Future<bool> connect(
    String targetIp,
    void Function(Uint8List packet) onInboundPacket,
  ) async {
    connectCalls++;
    return true;
  }

  @override
  void send(Uint8List packet) {
    sendCalls++;
  }

  @override
  void disconnect() {
    disconnectCalls++;
  }
}

class _CountingSensors implements SensorSourcePort {
  int startCalls = 0;
  int stopCalls = 0;
  void Function(double x, double y, double z, double w)? lastOnQuaternion;

  @override
  void start({
    required SensorMode mode,
    required void Function(double x, double y, double z) onAccelerometer,
    required void Function(double zRateRadPerSec, double dtSeconds) onGyroscope,
    void Function(double x, double y, double z, double w)? onQuaternion,
    void Function()? onQuaternionUnavailable,
  }) {
    startCalls++;
    lastOnQuaternion = onQuaternion;
  }

  @override
  void stop() {
    stopCalls++;
  }
}

class _RecordingDisplay implements DeviceDisplayPort {
  final List<bool> states = [];

  @override
  Future<void> setKeepScreenOn(bool enabled) async {
    states.add(enabled);
  }
}

class _RecordingHardwareKeys implements HardwareKeyPort {
  final List<LaunchTriggerKey> captureHistory = [];
  int stopCalls = 0;
  void Function(bool isPressed)? onTriggerChanged;

  @override
  Future<void> startListening({
    required LaunchTriggerKey captureKey,
    required void Function(bool isPressed) onTriggerChanged,
  }) async {
    this.onTriggerChanged = onTriggerChanged;
    captureHistory.add(captureKey);
  }

  @override
  Future<void> updateCaptureKey(LaunchTriggerKey captureKey) async {
    captureHistory.add(captureKey);
  }

  @override
  Future<void> stopListening() async {
    stopCalls++;
    onTriggerChanged = null;
  }
}

class _RecordingTransport implements TransportPort {
  final List<Uint8List> sent = [];

  @override
  Future<bool> connect(
    String targetIp,
    void Function(Uint8List packet) onInboundPacket,
  ) async =>
      true;

  @override
  void send(Uint8List packet) {
    sent.add(Uint8List.fromList(packet));
  }

  @override
  void disconnect() {}
}

class _NoopHaptics implements HapticsPort {
  @override
  Future<void> initialize() async {}

  @override
  void triggerFfb(
    int intensity, {
    HapticSource source = HapticSource.directInputConstant,
    int durationMs = 0,
  }) {}
}

void main() {
  test('DrivingSessionService does not start sensors/transport if disposed mid-start', () async {
    final storage = _DelayedStorage();
    final udp = _CountingTransport();
    final tcp = _CountingTransport();
    final sensors = _CountingSensors();
    final service = DrivingSessionService(
      storage: storage,
      udpTransport: udp,
      tcpTransport: tcp,
      sensors: sensors,
      haptics: _NoopHaptics(),
      display: _RecordingDisplay(),
      hardwareKeys: _RecordingHardwareKeys(),
    );

    final startFuture = service.start(
      targetIp: '192.168.1.10',
      connectionMode: ConnectionMode.wifi,
    );

    service.dispose();
    storage.settingsCompleter.complete(const AppSettings());
    final elements = await startFuture;

    expect(elements, isEmpty);
    expect(udp.connectCalls, 0);
    expect(sensors.startCalls, 0);
    expect(udp.sendCalls, 0);
  });

  test('MenuSessionService pauseDiscovery/resumeDiscovery and mid-init dispose work cleanly', () async {
    final storage = _DelayedStorage();
    final discovery = _CountingDiscovery();
    final menu = MenuSessionService(
      storage: storage,
      discovery: discovery,
      localization: LocalizationService(),
    );

    final initFuture = menu.initialize(() {});
    storage.settingsCompleter.complete(const AppSettings());
    await initFuture;

    expect(discovery.startCalls, 1);
    expect(discovery.probeCalls, 1);

    menu.pauseDiscovery();
    expect(discovery.stopCalls, 1);

    await menu.resumeDiscovery();
    expect(discovery.startCalls, 2);
    expect(discovery.probeCalls, 2);

    menu.dispose();
  });

  test('MenuSessionService does not start discovery if disposed while loading settings', () async {
    final storage = _DelayedStorage();
    final discovery = _CountingDiscovery();
    final menu = MenuSessionService(
      storage: storage,
      discovery: discovery,
      localization: LocalizationService(),
    );

    final initFuture = menu.initialize(() {});
    menu.dispose();
    storage.settingsCompleter.complete(const AppSettings());
    await initFuture;

    expect(discovery.startCalls, 0);
    expect(discovery.probeCalls, 0);
  });

  test('DrivingSessionService manages keepScreenOn and recenterSteering', () async {
    final storage = _DelayedStorage();
    final udp = _RecordingTransport();
    final tcp = _CountingTransport();
    final sensors = _CountingSensors();
    final display = _RecordingDisplay();
    final service = DrivingSessionService(
      storage: storage,
      udpTransport: udp,
      tcpTransport: tcp,
      sensors: sensors,
      haptics: _NoopHaptics(),
      display: display,
      hardwareKeys: _RecordingHardwareKeys(),
    );

    final startFuture = service.start(
      targetIp: '192.168.1.10',
      connectionMode: ConnectionMode.wifi,
    );
    storage.settingsCompleter.complete(const AppSettings());
    await startFuture;

    expect(display.states, [true]);
    expect(sensors.startCalls, 1);

    // Upright landscape quaternions (90 deg about Y: world-up along device -X)
    List<double> qMul(List<double> a, List<double> b) => [
          a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1],
          a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0],
          a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3],
          a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2],
        ];
    final qUpright = [0.0, sin(pi / 4), 0.0, cos(pi / 4)];
    List<double> uprightQz(double deg) {
      final half = deg * pi / 360.0;
      return qMul(qUpright, [0.0, 0.0, sin(half), cos(half)]);
    }

    // Upright at 0 deg, then rotated 90 deg (NOT horizontal) -> recenter rejected!
    var q = uprightQz(0);
    sensors.lastOnQuaternion?.call(q[0], q[1], q[2], q[3]);
    q = uprightQz(90);
    sensors.lastOnQuaternion?.call(q[0], q[1], q[2], q[3]);

    udp.sent.clear();
    expect(service.recenterSteering(), isFalse);
    expect(udp.sent, isEmpty);

    // Complete 360 deg turn back to physical horizontal -> recenter succeeds and sends 0 deg!
    for (final deg in [150.0, 210.0, 270.0, 330.0, 360.0]) {
      q = uprightQz(deg);
      sensors.lastOnQuaternion?.call(q[0], q[1], q[2], q[3]);
    }

    udp.sent.clear();
    expect(service.recenterSteering(), isTrue);

    expect(udp.sent, isNotEmpty);
    final latest = ByteData.sublistView(udp.sent.last);
    expect(latest.getUint8(2), 0x01); // MsgTypeInput
    expect(latest.getFloat32(8, Endian.little), closeTo(0.0, 0.05));

    service.dispose();
    expect(display.states, [true, false]);
  });

  test('DrivingSessionService handles single volume key auto bite-point launch and config update', () async {
    final storage = _DelayedStorage();
    final udp = _RecordingTransport();
    final tcp = _CountingTransport();
    final sensors = _CountingSensors();
    final display = _RecordingDisplay();
    final hardwareKeys = _RecordingHardwareKeys();
    final service = DrivingSessionService(
      storage: storage,
      udpTransport: udp,
      tcpTransport: tcp,
      sensors: sensors,
      haptics: _NoopHaptics(),
      display: display,
      hardwareKeys: hardwareKeys,
    );

    final startFuture = service.start(
      targetIp: '192.168.1.10',
      connectionMode: ConnectionMode.wifi,
    );
    storage.settingsCompleter.complete(
      const AppSettings(
        launchTriggerKey: LaunchTriggerKey.volumeDown,
        bitePointPercent: 0.55,
        launchReleaseMs: 600,
      ),
    );
    await startFuture;

    expect(hardwareKeys.captureHistory, [LaunchTriggerKey.volumeDown]);

    // Press single mapped volume key -> clutch 100% (32767)
    udp.sent.clear();
    hardwareKeys.onTriggerChanged?.call(true);
    expect(udp.sent, isNotEmpty);
    expect(ByteData.sublistView(udp.sent.last).getUint16(16, Endian.little), 32767);

    // Release -> instant drop to configured bite point 55% (~18022)
    udp.sent.clear();
    hardwareKeys.onTriggerChanged?.call(false);
    expect(udp.sent, isNotEmpty);
    expect(
      ByteData.sublistView(udp.sent.last).getUint16(16, Endian.little),
      closeTo((0.55 * 32767).round(), 2),
    );

    // Update config in-game -> updates captured key & persists
    await service.updateLaunchConfig(
      triggerKey: LaunchTriggerKey.volumeUp,
      bitePointPercent: 0.62,
      releaseMs: 800,
    );
    expect(hardwareKeys.captureHistory, [
      LaunchTriggerKey.volumeDown,
      LaunchTriggerKey.volumeUp,
    ]);
    expect(storage.savedSettings?.launchTriggerKey, LaunchTriggerKey.volumeUp);
    expect(storage.savedSettings?.bitePointPercent, closeTo(0.62, 0.001));
    expect(storage.savedSettings?.launchReleaseMs, 800);

    service.dispose();
    expect(hardwareKeys.stopCalls, 1);
  });
}
