import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../application/services/localization_service.dart';
import '../../application/services/menu_session_service.dart';
import '../../domain/enums/connection_mode.dart';
import '../../domain/enums/sensor_mode.dart';

class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({
    super.key,
    required this.sessionService,
    required this.localization,
  });

  final MenuSessionService sessionService;
  final LocalizationService localization;

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    widget.sessionService.initialize(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    widget.sessionService.dispose();
    super.dispose();
  }

  void _showSettingsDialog() {
    final current = widget.sessionService.settings;
    bool tempUsb = current.isUsbMode;
    String tempLang = widget.localization.currentLanguage;
    SensorMode tempSensor = current.sensorMode;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(widget.localization.get('conn_settings')),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    decoration: InputDecoration(
                      labelText: widget.localization.get('language'),
                    ),
                    initialValue: tempLang,
                    items: const [
                      DropdownMenuItem(value: 'en', child: Text('English')),
                      DropdownMenuItem(value: 'es', child: Text('Español')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => tempLang = val);
                      }
                    },
                  ),
                  const SizedBox(height: 15),
                  DropdownButtonFormField<SensorMode>(
                    decoration: InputDecoration(
                      labelText: widget.localization.get('sensor_mode'),
                    ),
                    initialValue: tempSensor,
                    items: [
                      DropdownMenuItem(
                        value: SensorMode.accelerometer,
                        child: Text(widget.localization.get('sensor_accel')),
                      ),
                      DropdownMenuItem(
                        value: SensorMode.gyroscope,
                        child: Text(widget.localization.get('sensor_gyro')),
                      ),
                      DropdownMenuItem(
                        value: SensorMode.fusion,
                        child: Text(widget.localization.get('sensor_fusion')),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => tempSensor = val);
                      }
                    },
                  ),
                  const SizedBox(height: 15),
                  SwitchListTile(
                    title: Text(widget.localization.get('usb_mode')),
                    subtitle: Text(widget.localization.get('adb_rec')),
                    value: tempUsb,
                    onChanged: (val) {
                      setDialogState(() => tempUsb = val);
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Text(
                      widget.localization.get('wifi_hint'),
                      style:
                          const TextStyle(fontSize: 12, color: Colors.white54),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(widget.localization.get('cancel')),
                ),
                ElevatedButton(
                  onPressed: () {
                    widget.sessionService.saveSettings(
                      isUsbMode: tempUsb,
                      language: tempLang,
                      sensorMode: tempSensor,
                    );
                    Navigator.pop(context);
                  },
                  child: Text(widget.localization.get('save')),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.info_outline, color: Colors.blueAccent),
              const SizedBox(width: 10),
              Text(widget.localization.get('about')),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'VWheel Mobile',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                widget.localization.get('version'),
                style: const TextStyle(color: Colors.greenAccent),
              ),
              const SizedBox(height: 20),
              const Divider(color: Colors.white24),
              const SizedBox(height: 10),
              Text(
                widget.localization.get('created_by'),
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
              const Text(
                'Adi',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 15),
              Text(
                widget.localization.get('feedback'),
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
              const SizedBox(height: 5),
              const Row(
                children: [
                  Icon(Icons.alternate_email, size: 16, color: Colors.white54),
                  SizedBox(width: 5),
                  SelectableText(
                    'X: @ItsAdi916',
                    style: TextStyle(
                      color: Colors.blueAccent,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(widget.localization.get('close')),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final connection = widget.sessionService.connectionState;
    final activeSlot = widget.sessionService.settings.activeSlot;
    final isReady = connection.isReady;
    final isUsb = connection.mode == ConnectionMode.usb;
    final statusLabel = isUsb
        ? widget.localization.get('usb_enabled')
        : '${widget.localization.get('target')}${connection.targetIp ?? widget.localization.get('searching')}';

    return Scaffold(
      appBar: AppBar(
        title: const Text('VWheel'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'settings') _showSettingsDialog();
              if (value == 'about') _showAboutDialog();
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'settings',
                child: Text(widget.localization.get('settings')),
              ),
              PopupMenuItem(
                value: 'about',
                child: Text(widget.localization.get('about')),
              ),
            ],
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  isUsb
                      ? Icons.usb
                      : (isReady ? Icons.wifi : Icons.wifi_find),
                  size: 64,
                  color: isReady ? Colors.greenAccent : Colors.white54,
                ),
                const SizedBox(height: 16),
                Text(
                  statusLabel,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isReady ? Colors.greenAccent : Colors.white54,
                    fontSize: 16,
                    fontWeight: isReady ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                const SizedBox(height: 40),
                Text(
                  widget.localization.get('selected_layout'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white54),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(4, (index) {
                    final slot = index + 1;
                    final isSelected = activeSlot == slot;
                    return GestureDetector(
                      onTap: () => widget.sessionService.changeSlot(slot),
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 5),
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 16,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? Colors.green[800]
                              : Colors.transparent,
                          border: Border.all(
                            color: isSelected
                                ? Colors.greenAccent
                                : Colors.white24,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'S$slot',
                          style: TextStyle(
                            color: isSelected ? Colors.white : Colors.white54,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 30),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    backgroundColor:
                        isReady ? Colors.green[800] : Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(
                        color: isReady ? Colors.greenAccent : Colors.white24,
                        width: 2,
                      ),
                    ),
                  ),
                  onPressed: isReady
                      ? () => Navigator.pushNamed(
                            context,
                            '/play',
                            arguments: connection.targetIp,
                          )
                      : null,
                  child: Text(
                    widget.localization.get('start'),
                    style: TextStyle(
                      fontSize: 18,
                      color: isReady ? Colors.white : Colors.white24,
                      letterSpacing: 2,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    side: const BorderSide(color: Colors.white54, width: 1),
                  ),
                  onPressed: () => Navigator.pushNamed(context, '/editor'),
                  child: Text(
                    widget.localization.get('edit'),
                    style: const TextStyle(fontSize: 18, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
