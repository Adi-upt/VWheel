import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vwheel_mobile/application/ports/discovery_port.dart';
import 'package:vwheel_mobile/application/ports/haptics_port.dart';
import 'package:vwheel_mobile/application/ports/sensor_source_port.dart';
import 'package:vwheel_mobile/application/ports/storage_port.dart';
import 'package:vwheel_mobile/application/ports/transport_port.dart';
import 'package:vwheel_mobile/application/services/driving_session_service.dart';
import 'package:vwheel_mobile/application/services/localization_service.dart';
import 'package:vwheel_mobile/application/services/menu_session_service.dart';
import 'package:vwheel_mobile/domain/enums/connection_mode.dart';
import 'package:vwheel_mobile/domain/enums/sensor_mode.dart';
import 'package:vwheel_mobile/domain/models/app_settings.dart';
import 'package:vwheel_mobile/domain/models/vwheel_element.dart';

class _DelayedStorage implements StoragePort {
  final Completer<AppSettings> settingsCompleter = Completer<AppSettings>();

  @override
  Future<AppSettings> loadSettings() => settingsCompleter.future;

  @override
  Future<void> saveSettings(AppSettings settings) async {}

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

  @override
  void start({
    required SensorMode mode,
    required void Function(double x, double y, double z) onAccelerometer,
    required void Function(double zRateRadPerSec, double dtSeconds) onGyroscope,
  }) {
    startCalls++;
  }

  @override
  void stop() {
    stopCalls++;
  }
}

class _NoopHaptics implements HapticsPort {
  @override
  Future<void> initialize() async {}

  @override
  void triggerFfb(int intensity) {}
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
}
