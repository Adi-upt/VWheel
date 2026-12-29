import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'application/services/localization_service.dart';
import 'infrastructure/adapters/device/method_channel_display_adapter.dart';
import 'infrastructure/adapters/device/method_channel_hardware_key_adapter.dart';
import 'infrastructure/adapters/haptics/vibration_haptics_adapter.dart';
import 'infrastructure/adapters/network/tcp_transport_adapter.dart';
import 'infrastructure/adapters/network/udp_discovery_adapter.dart';
import 'infrastructure/adapters/network/udp_transport_adapter.dart';
import 'infrastructure/adapters/sensors/sensors_plus_adapter.dart';
import 'infrastructure/adapters/storage/shared_prefs_storage_adapter.dart';
import 'presentation/app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storage = SharedPrefsStorageAdapter();
  final settings = await storage.loadSettings();
  final localization = LocalizationService(initialLanguage: settings.language);
  final discovery = UdpDiscoveryAdapter();
  final udpTransport = UdpTransportAdapter();
  final tcpTransport = TcpTransportAdapter();
  final sensors = SensorsPlusAdapter();
  final haptics = VibrationHapticsAdapter();
  final display = MethodChannelDisplayAdapter();
  final hardwareKeys = MethodChannelHardwareKeyAdapter();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  runApp(
    VWheelApp(
      localization: localization,
      storage: storage,
      discovery: discovery,
      udpTransport: udpTransport,
      tcpTransport: tcpTransport,
      sensors: sensors,
      haptics: haptics,
      display: display,
      hardwareKeys: hardwareKeys,
    ),
  );
}
