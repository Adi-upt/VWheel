import 'package:flutter/material.dart';

import '../application/ports/device_display_port.dart';
import '../application/ports/discovery_port.dart';
import '../application/ports/haptics_port.dart';
import '../application/ports/hardware_key_port.dart';
import '../application/ports/sensor_source_port.dart';
import '../application/ports/storage_port.dart';
import '../application/ports/transport_port.dart';
import '../application/services/driving_session_service.dart';
import '../application/services/localization_service.dart';
import '../application/services/menu_session_service.dart';
import 'screens/driving_screen.dart';
import 'screens/editor_screen.dart';
import 'screens/main_menu_screen.dart';

class VWheelApp extends StatefulWidget {
  const VWheelApp({
    super.key,
    required this.localization,
    required this.storage,
    required this.discovery,
    required this.udpTransport,
    required this.tcpTransport,
    required this.sensors,
    required this.haptics,
    required this.display,
    required this.hardwareKeys,
  });

  final LocalizationService localization;
  final StoragePort storage;
  final DiscoveryPort discovery;
  final TransportPort udpTransport;
  final TransportPort tcpTransport;
  final SensorSourcePort sensors;
  final HapticsPort haptics;
  final DeviceDisplayPort display;
  final HardwareKeyPort hardwareKeys;

  @override
  State<VWheelApp> createState() => _VWheelAppState();
}

class _VWheelAppState extends State<VWheelApp> {
  late final ValueNotifier<String> _langNotifier;

  @override
  void initState() {
    super.initState();
    _langNotifier = ValueNotifier<String>(widget.localization.currentLanguage);
    widget.localization.addListener(_onLanguageChanged);
  }

  void _onLanguageChanged(String lang) {
    _langNotifier.value = lang;
  }

  @override
  void dispose() {
    widget.localization.removeListener(_onLanguageChanged);
    _langNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: _langNotifier,
      builder: (context, _, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'VWheel Mobile',
          theme: ThemeData.dark().copyWith(
            primaryColor: Colors.blueAccent,
            scaffoldBackgroundColor: const Color(0xFF0A0A0A),
          ),
          initialRoute: '/',
          routes: {
            '/': (context) => MainMenuScreen(
                  sessionService: MenuSessionService(
                    storage: widget.storage,
                    discovery: widget.discovery,
                    localization: widget.localization,
                  ),
                  localization: widget.localization,
                ),
            '/play': (context) => DrivingScreen(
                  sessionService: DrivingSessionService(
                    storage: widget.storage,
                    udpTransport: widget.udpTransport,
                    tcpTransport: widget.tcpTransport,
                    sensors: widget.sensors,
                    haptics: widget.haptics,
                    display: widget.display,
                    hardwareKeys: widget.hardwareKeys,
                  ),
                  localization: widget.localization,
                ),
            '/editor': (context) => EditorScreen(
                  storage: widget.storage,
                  localization: widget.localization,
                ),
          },
        );
      },
    );
  }
}
