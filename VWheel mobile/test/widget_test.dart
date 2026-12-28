import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vwheel_mobile/application/ports/device_display_port.dart';
import 'package:vwheel_mobile/application/ports/discovery_port.dart';
import 'package:vwheel_mobile/application/ports/haptics_port.dart';
import 'package:vwheel_mobile/application/ports/hardware_key_port.dart';
import 'package:vwheel_mobile/application/ports/sensor_source_port.dart';
import 'package:vwheel_mobile/application/ports/storage_port.dart';
import 'package:vwheel_mobile/application/ports/transport_port.dart';
import 'package:vwheel_mobile/application/services/localization_service.dart';
import 'package:vwheel_mobile/domain/enums/haptic_source.dart';
import 'package:vwheel_mobile/domain/enums/launch_trigger_key.dart';
import 'package:vwheel_mobile/domain/enums/sensor_mode.dart';
import 'package:vwheel_mobile/domain/models/app_settings.dart';
import 'package:vwheel_mobile/domain/models/vwheel_element.dart';
import 'package:vwheel_mobile/presentation/app.dart';

class _FakeStorage implements StoragePort {
  @override
  Future<AppSettings> loadSettings() async => const AppSettings();

  @override
  Future<void> saveSettings(AppSettings settings) async {}

  @override
  Future<void> saveActiveSlot(int slot) async {}

  @override
  Future<List<VWheelElement>> loadLayout(int slot) async => [];

  @override
  Future<void> saveLayout(int slot, List<VWheelElement> elements) async {}
}

class _FakeDiscovery implements DiscoveryPort {
  @override
  Future<void> start(void Function(String discoveredIp) onDiscovered) async {}

  @override
  Future<bool> probeUsbAdb() async => false;

  @override
  void stop() {}
}

class _FakeTransport implements TransportPort {
  @override
  Future<bool> connect(
    String targetIp,
    void Function(Uint8List packet) onInboundPacket,
  ) async =>
      true;

  @override
  void send(Uint8List packet) {}

  @override
  void disconnect() {}
}

class _FakeSensors implements SensorSourcePort {
  @override
  void start({
    required SensorMode mode,
    required void Function(double x, double y, double z) onAccelerometer,
    required void Function(double zRateRadPerSec, double dtSeconds) onGyroscope,
    void Function(double x, double y, double z, double w)? onQuaternion,
    void Function()? onQuaternionUnavailable,
  }) {}

  @override
  void stop() {}
}

class _FakeHaptics implements HapticsPort {
  @override
  Future<void> initialize() async {}

  @override
  void triggerFfb(
    int intensity, {
    HapticSource source = HapticSource.directInputConstant,
    int durationMs = 0,
  }) {}
}

class _FakeDisplay implements DeviceDisplayPort {
  @override
  Future<void> setKeepScreenOn(bool enabled) async {}
}

class _FakeHardwareKeys implements HardwareKeyPort {
  @override
  Future<void> startListening({
    required LaunchTriggerKey captureKey,
    required void Function(bool isPressed) onTriggerChanged,
  }) async {}

  @override
  Future<void> updateCaptureKey(LaunchTriggerKey captureKey) async {}

  @override
  Future<void> stopListening() async {}
}

void main() {
  testWidgets('VWheelApp renders main menu cleanly', (WidgetTester tester) async {
    await tester.pumpWidget(
      VWheelApp(
        localization: LocalizationService(),
        storage: _FakeStorage(),
        discovery: _FakeDiscovery(),
        udpTransport: _FakeTransport(),
        tcpTransport: _FakeTransport(),
        sensors: _FakeSensors(),
        haptics: _FakeHaptics(),
        display: _FakeDisplay(),
        hardwareKeys: _FakeHardwareKeys(),
      ),
    );
    await tester.pump();

    expect(find.text('VWheel'), findsOneWidget);
    expect(find.text('START DRIVING'), findsOneWidget);
    expect(find.text('EDIT LAYOUT'), findsOneWidget);
  });
}
