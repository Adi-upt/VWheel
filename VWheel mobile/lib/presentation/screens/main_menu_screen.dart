import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../application/services/localization_service.dart';
import '../../application/services/menu_session_service.dart';
import '../../domain/enums/connection_mode.dart';
import '../../domain/enums/launch_trigger_key.dart';
import '../../domain/enums/sensor_mode.dart';
import '../../domain/models/driving_route_args.dart';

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
    ConnectionMode tempConnMode = current.connectionMode;
    String tempLang = widget.localization.currentLanguage;
    SensorMode tempSensor = current.sensorMode;
    double tempMaxRotation = current.maxRotationDegrees;
    bool tempInvertSteering = current.invertSteering;
    bool tempHapticsEnabled = current.hapticsEnabled;
    double tempHapticGain = current.hapticGain.clamp(0.4, 1.25);
    LaunchTriggerKey tempLaunchKey = current.launchTriggerKey;
    double tempBitePoint = current.bitePointPercent.clamp(0.20, 0.85);
    int tempLaunchReleaseMs = current.launchReleaseMs.clamp(200, 2000);

    const rotationOptions = <double>[180, 270, 360, 540, 720, 900, 1080];
    if (!rotationOptions.contains(tempMaxRotation)) {
      tempMaxRotation = 360.0;
    }

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(widget.localization.get('conn_settings')),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: widget.localization.get('language'),
                      ),
                      initialValue: tempLang,
                      items: const [
                        DropdownMenuItem(
                          value: 'en',
                          child: Text(
                            'English',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'es',
                          child: Text(
                            'Español',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => tempLang = val);
                        }
                      },
                    ),
                    const SizedBox(height: 15),
                    DropdownButtonFormField<SensorMode>(
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: widget.localization.get('sensor_mode'),
                      ),
                      initialValue: tempSensor,
                      items: [
                        DropdownMenuItem(
                          value: SensorMode.gameRotation3d,
                          child: Text(
                            widget.localization.get('sensor_3d'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: SensorMode.fusion,
                          child: Text(
                            widget.localization.get('sensor_fusion'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: SensorMode.gyroscope,
                          child: Text(
                            widget.localization.get('sensor_gyro'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: SensorMode.accelerometer,
                          child: Text(
                            widget.localization.get('sensor_accel'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => tempSensor = val);
                        }
                      },
                    ),
                    const SizedBox(height: 15),
                    DropdownButtonFormField<double>(
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: widget.localization.get('steering_lock'),
                      ),
                      initialValue: tempMaxRotation,
                      items: rotationOptions
                          .map(
                            (deg) => DropdownMenuItem<double>(
                              value: deg,
                              child: Text(
                                '${deg.round()}°',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => tempMaxRotation = val);
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(widget.localization.get('invert_steering')),
                      value: tempInvertSteering,
                      onChanged: (val) {
                        setDialogState(() => tempInvertSteering = val);
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(widget.localization.get('haptics_enabled')),
                      value: tempHapticsEnabled,
                      onChanged: (val) {
                        setDialogState(() => tempHapticsEnabled = val);
                      },
                    ),
                    if (tempHapticsEnabled)
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text(
                              '${widget.localization.get('haptic_gain')}: ${(tempHapticGain * 100).round()}%',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white70,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Slider(
                              value: tempHapticGain,
                              min: 0.4,
                              max: 1.25,
                              onChanged: (val) {
                                setDialogState(() => tempHapticGain = val);
                              },
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<LaunchTriggerKey>(
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: widget.localization.get('launch_key'),
                      ),
                      initialValue: tempLaunchKey,
                      items: [
                        DropdownMenuItem(
                          value: LaunchTriggerKey.volumeDown,
                          child: Text(
                            widget.localization.get('launch_key_vol_down'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: LaunchTriggerKey.volumeUp,
                          child: Text(
                            widget.localization.get('launch_key_vol_up'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: LaunchTriggerKey.none,
                          child: Text(
                            widget.localization.get('launch_key_none'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => tempLaunchKey = val);
                        }
                      },
                    ),
                    if (tempLaunchKey != LaunchTriggerKey.none) ...[
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text(
                              '${widget.localization.get('bite_point')}: ${(tempBitePoint * 100).round()}%',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white70,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Slider(
                              value: tempBitePoint,
                              min: 0.20,
                              max: 0.85,
                              onChanged: (val) {
                                setDialogState(() => tempBitePoint = val);
                              },
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text(
                              '${widget.localization.get('launch_release')}: ${(tempLaunchReleaseMs / 1000.0).toStringAsFixed(1)}s',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white70,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Slider(
                              value: tempLaunchReleaseMs.toDouble(),
                              min: 200,
                              max: 2000,
                              divisions: 18,
                              onChanged: (val) {
                                setDialogState(
                                  () => tempLaunchReleaseMs = val.round(),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    DropdownButtonFormField<ConnectionMode>(
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: widget.localization.get('conn_mode'),
                      ),
                      initialValue: tempConnMode,
                      items: [
                        DropdownMenuItem(
                          value: ConnectionMode.auto,
                          child: Text(
                            widget.localization.get('conn_auto'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: ConnectionMode.wifi,
                          child: Text(
                            widget.localization.get('conn_wifi'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: ConnectionMode.usb,
                          child: Text(
                            widget.localization.get('conn_usb'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => tempConnMode = val);
                        }
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 12.0),
                      child: Text(
                        widget.localization.get('wifi_hint'),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white54,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(widget.localization.get('cancel')),
                ),
                ElevatedButton(
                  onPressed: () {
                    widget.sessionService.saveSettings(
                      connectionMode: tempConnMode,
                      language: tempLang,
                      sensorMode: tempSensor,
                      maxRotationDegrees: tempMaxRotation,
                      invertSteering: tempInvertSteering,
                      hapticsEnabled: tempHapticsEnabled,
                      hapticGain: tempHapticGain,
                      launchTriggerKey: tempLaunchKey,
                      bitePointPercent: tempBitePoint,
                      launchReleaseMs: tempLaunchReleaseMs,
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
    final statusLabel = !isReady
        ? widget.localization.get('searching')
        : isUsb
            ? widget.localization.get('usb_enabled')
            : '${widget.localization.get('wifi_enabled')}\n${widget.localization.get('target')}${connection.targetIp}';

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
                  isUsb && isReady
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
                      ? () async {
                          widget.sessionService.pauseDiscovery();
                          await Navigator.pushNamed(
                            context,
                            '/play',
                            arguments: DrivingRouteArgs(
                              targetIp: connection.targetIp!,
                              connectionMode: connection.mode,
                            ),
                          );
                          if (mounted) {
                            await widget.sessionService.resumeDiscovery();
                          }
                        }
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
                  onPressed: () async {
                    widget.sessionService.pauseDiscovery();
                    await Navigator.pushNamed(context, '/editor');
                    if (mounted) {
                      await widget.sessionService.resumeDiscovery();
                    }
                  },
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
