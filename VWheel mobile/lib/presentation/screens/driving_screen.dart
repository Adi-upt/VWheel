import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../application/services/driving_session_service.dart';
import '../../application/services/localization_service.dart';
import '../../domain/enums/connection_mode.dart';
import '../../domain/enums/launch_trigger_key.dart';
import '../../domain/models/driving_route_args.dart';
import '../../domain/models/telemetry_frame.dart';
import '../../domain/models/vwheel_element.dart';
import '../../domain/states/launch_clutch_state.dart';
import '../widgets/driving_control_element.dart';
import '../widgets/telemetry_dashboard_widget.dart';

class DrivingScreen extends StatefulWidget {
  const DrivingScreen({
    super.key,
    required this.sessionService,
    required this.localization,
  });

  final DrivingSessionService sessionService;
  final LocalizationService localization;

  @override
  State<DrivingScreen> createState() => _DrivingScreenState();
}

class _DrivingScreenState extends State<DrivingScreen> {
  List<VWheelElement> uiElements = [];
  final Map<String, ValueNotifier<double>> _sliderNotifiers = {};
  final Map<String, ValueNotifier<bool>> _buttonNotifiers = {};
  final ValueNotifier<TelemetryFrame> _telemetryNotifier =
      ValueNotifier<TelemetryFrame>(const TelemetryFrame());
  final ValueNotifier<int?> _pingNotifier = ValueNotifier<int?>(null);
  final ValueNotifier<int> _angleDegNotifier = ValueNotifier<int>(0);
  final ValueNotifier<bool> _canRecenterNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<({LaunchPhase phase, double clutchPercent})>
      _launchNotifier =
      ValueNotifier<({LaunchPhase phase, double clutchPercent})>(
    (phase: LaunchPhase.idle, clutchPercent: 0.0),
  );

  ConnectionMode _activeMode = ConnectionMode.wifi;
  bool _initialized = false;
  bool _showLaunchConfig = false;
  String? _recenterToastText;
  bool _recenterToastOk = false;
  Timer? _recenterToastTimer;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is DrivingRouteArgs) {
      _activeMode = args.connectionMode;
      _startSession(args.targetIp, args.connectionMode);
    } else if (args is String) {
      _activeMode = ConnectionMode.wifi;
      _startSession(args, ConnectionMode.wifi);
    }
  }

  Future<void> _startSession(String targetIp, ConnectionMode mode) async {
    final elements = await widget.sessionService.start(
      targetIp: targetIp,
      connectionMode: mode,
      onTelemetry: (frame) {
        if (mounted) _telemetryNotifier.value = frame;
      },
      onPingUpdated: (pingMs) {
        if (mounted) _pingNotifier.value = pingMs;
      },
      onSteeringAngleChanged: (angle) {
        final rounded = angle.round();
        if (mounted && _angleDegNotifier.value != rounded) {
          _angleDegNotifier.value = rounded;
        }
      },
      onCanRecenterChanged: (canRecenter) {
        if (mounted) _canRecenterNotifier.value = canRecenter;
      },
      onLaunchStateChanged: (phase, clutchPercent) {
        if (mounted) {
          _launchNotifier.value = (phase: phase, clutchPercent: clutchPercent);
        }
      },
    );
    if (!mounted) return;

    for (final el in elements) {
      if (el.type == 'slider') {
        _sliderNotifiers[el.id] = ValueNotifier<double>(0.0);
      } else if (el.type == 'button') {
        _buttonNotifiers[el.id] = ValueNotifier<bool>(false);
      }
    }

    setState(() {
      uiElements = elements;
    });
  }

  void _handleRecenterTap() {
    final ok = widget.sessionService.recenterSteering();
    _recenterToastTimer?.cancel();
    setState(() {
      _recenterToastOk = ok;
      _recenterToastText = widget.localization.get(
        ok ? 'recenter_done' : 'recenter_need_level',
      );
    });
    _recenterToastTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) {
        setState(() => _recenterToastText = null);
      }
    });
  }

  @override
  void dispose() {
    _recenterToastTimer?.cancel();
    widget.sessionService.dispose();
    _telemetryNotifier.dispose();
    _pingNotifier.dispose();
    _angleDegNotifier.dispose();
    _canRecenterNotifier.dispose();
    _launchNotifier.dispose();
    for (final notifier in _sliderNotifiers.values) {
      notifier.dispose();
    }
    for (final notifier in _buttonNotifiers.values) {
      notifier.dispose();
    }
    super.dispose();
  }

  Future<bool> _showExitConfirmationDialog() async {
    return await showDialog<bool>(
          context: context,
          builder: (context) {
            return AlertDialog(
              title: Text(widget.localization.get('exit_driving')),
              content: Text(widget.localization.get('exit_msg')),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(
                    widget.localization.get('cancel'),
                    style: const TextStyle(color: Colors.white70),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                  ),
                  onPressed: () => Navigator.of(context).pop(true),
                  child: Text(
                    widget.localization.get('exit'),
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            );
          },
        ) ??
        false;
  }

  Widget _buildLaunchPill() {
    return ValueListenableBuilder<({LaunchPhase phase, double clutchPercent})>(
      valueListenable: _launchNotifier,
      builder: (context, launch, _) {
        final settings = widget.sessionService.currentSettings;
        final isDisabled = settings.launchTriggerKey == LaunchTriggerKey.none;
        final bitePct = (settings.bitePointPercent * 100).round();
        final currentPct = (launch.clutchPercent * 100).round();

        final (String label, Color color) = switch (launch.phase) {
          LaunchPhase.armed => ('LAUNCH $currentPct%', Colors.amberAccent),
          LaunchPhase.biteHold => ('BITE $currentPct%', Colors.greenAccent),
          LaunchPhase.releasing => ('LC $currentPct%', Colors.cyanAccent),
          LaunchPhase.idle => isDisabled
              ? ('LC OFF', Colors.white38)
              : ('LC $bitePct%', Colors.orangeAccent),
        };

        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) {
            setState(() => _showLaunchConfig = !_showLaunchConfig);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: color.withValues(alpha: _showLaunchConfig ? 0.9 : 0.45),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.rocket_launch, size: 12, color: color),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLaunchConfigPanel() {
    final settings = widget.sessionService.currentSettings;
    final bitePct = (settings.bitePointPercent * 100).round();
    final releaseMs = settings.launchReleaseMs;

    return Positioned(
      top: 42,
      left: 0,
      right: 0,
      child: Center(
        child: Container(
          width: 340,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xE614171C),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.orangeAccent.withValues(alpha: 0.65),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    widget.localization.get('launch_panel_title'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Colors.orangeAccent,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _showLaunchConfig = false),
                    child: const Icon(
                      Icons.close,
                      size: 18,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  SizedBox(
                    width: 68,
                    child: Text(
                      widget.localization.get('bite_point'),
                      style: const TextStyle(fontSize: 11, color: Colors.white70),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  _stepButton(
                    icon: Icons.remove,
                    onTap: () async {
                      await widget.sessionService.updateLaunchConfig(
                        bitePointPercent: settings.bitePointPercent - 0.01,
                      );
                      if (mounted) setState(() {});
                    },
                  ),
                  Expanded(
                    child: Slider(
                      value: settings.bitePointPercent.clamp(0.20, 0.85),
                      min: 0.20,
                      max: 0.85,
                      activeColor: Colors.orangeAccent,
                      onChanged: (v) async {
                        await widget.sessionService.updateLaunchConfig(
                          bitePointPercent: v,
                        );
                        if (mounted) setState(() {});
                      },
                    ),
                  ),
                  _stepButton(
                    icon: Icons.add,
                    onTap: () async {
                      await widget.sessionService.updateLaunchConfig(
                        bitePointPercent: settings.bitePointPercent + 0.01,
                      );
                      if (mounted) setState(() {});
                    },
                  ),
                  SizedBox(
                    width: 36,
                    child: Text(
                      '$bitePct%',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  SizedBox(
                    width: 68,
                    child: Text(
                      widget.localization.get('launch_release'),
                      style: const TextStyle(fontSize: 11, color: Colors.white70),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  _stepButton(
                    icon: Icons.remove,
                    onTap: () async {
                      await widget.sessionService.updateLaunchConfig(
                        releaseMs: releaseMs - 100,
                      );
                      if (mounted) setState(() {});
                    },
                  ),
                  Expanded(
                    child: Slider(
                      value: releaseMs.toDouble().clamp(200, 2000),
                      min: 200,
                      max: 2000,
                      divisions: 18,
                      activeColor: Colors.cyanAccent,
                      onChanged: (v) async {
                        await widget.sessionService.updateLaunchConfig(
                          releaseMs: v.round(),
                        );
                        if (mounted) setState(() {});
                      },
                    ),
                  ),
                  _stepButton(
                    icon: Icons.add,
                    onTap: () async {
                      await widget.sessionService.updateLaunchConfig(
                        releaseMs: releaseMs + 100,
                      );
                      if (mounted) setState(() {});
                    },
                  ),
                  SizedBox(
                    width: 36,
                    child: Text(
                      '${(releaseMs / 1000.0).toStringAsFixed(1)}s',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _keyChip(
                    label: widget.localization.get('vol_down_short'),
                    selected:
                        settings.launchTriggerKey == LaunchTriggerKey.volumeDown,
                    onTap: () async {
                      await widget.sessionService.updateLaunchConfig(
                        triggerKey: LaunchTriggerKey.volumeDown,
                      );
                      if (mounted) setState(() {});
                    },
                  ),
                  const SizedBox(width: 8),
                  _keyChip(
                    label: widget.localization.get('vol_up_short'),
                    selected:
                        settings.launchTriggerKey == LaunchTriggerKey.volumeUp,
                    onTap: () async {
                      await widget.sessionService.updateLaunchConfig(
                        triggerKey: LaunchTriggerKey.volumeUp,
                      );
                      if (mounted) setState(() {});
                    },
                  ),
                  const SizedBox(width: 8),
                  _keyChip(
                    label: widget.localization.get('off_short'),
                    selected: settings.launchTriggerKey == LaunchTriggerKey.none,
                    onTap: () async {
                      await widget.sessionService.updateLaunchConfig(
                        triggerKey: LaunchTriggerKey.none,
                      );
                      if (mounted) setState(() {});
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stepButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white12,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(icon, size: 15, color: Colors.white),
      ),
    );
  }

  Widget _keyChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? Colors.orangeAccent.withValues(alpha: 0.25)
              : Colors.white10,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? Colors.orangeAccent : Colors.white24,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: selected ? Colors.orangeAccent : Colors.white70,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final linkLabel = _activeMode == ConnectionMode.usb ? 'USB' : 'Wi-Fi';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _showExitConfirmationDialog();
        if (shouldPop && context.mounted) {
          SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
          SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        body: LayoutBuilder(
          builder: (context, constraints) {
            final canvasW = constraints.maxWidth;
            final canvasH = constraints.maxHeight;

            return Stack(
              children: [
                ...uiElements.map((element) {
                  final rect = element.toPixels(canvasW, canvasH);

                  if (element.type == 'telemetry') {
                    return Positioned(
                      left: rect.left,
                      top: rect.top,
                      child: ValueListenableBuilder<TelemetryFrame>(
                        valueListenable: _telemetryNotifier,
                        builder: (context, frame, _) {
                          return TelemetryDashboardWidget(
                            width: rect.width,
                            height: rect.height,
                            frame: frame,
                          );
                        },
                      ),
                    );
                  }

                  return Positioned(
                    left: rect.left,
                    top: rect.top,
                    child: DrivingControlElement(
                      element: element,
                      width: rect.width,
                      height: rect.height,
                      buttonNotifier: _buttonNotifiers[element.id],
                      sliderNotifier: _sliderNotifiers[element.id],
                      onButtonChanged: (pressed) {
                        _buttonNotifiers[element.id]?.value = pressed;
                        widget.sessionService
                            .setButton(element.bindIndex, pressed);
                      },
                      onSliderChanged: (percent) {
                        _sliderNotifiers[element.id]?.value = percent;
                        widget.sessionService
                            .setAxisPercent(element.bindIndex, percent);
                      },
                      onSliderReleased: () {
                        _sliderNotifiers[element.id]?.value = 0.0;
                        widget.sessionService.releaseAxis(element.bindIndex);
                      },
                    ),
                  );
                }),
                Positioned(
                  top: 8,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IgnorePointer(
                          child: ValueListenableBuilder<int?>(
                            valueListenable: _pingNotifier,
                            builder: (context, pingMs, _) {
                              return ValueListenableBuilder<int>(
                                valueListenable: _angleDegNotifier,
                                builder: (context, angleDeg, _) {
                                  final linkPart = pingMs == null
                                      ? linkLabel
                                      : '$linkLabel • ${pingMs}ms';
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      '$linkPart | $angleDeg°',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.white60,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        ValueListenableBuilder<bool>(
                          valueListenable: _canRecenterNotifier,
                          builder: (context, canRecenter, _) {
                            final recenterColor = canRecenter
                                ? Colors.cyanAccent
                                : Colors.white38;
                            return Listener(
                              behavior: HitTestBehavior.opaque,
                              onPointerDown: (_) => _handleRecenterTap(),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: recenterColor.withValues(
                                      alpha: canRecenter ? 0.55 : 0.25,
                                    ),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.center_focus_strong,
                                      size: 13,
                                      color: recenterColor,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      widget.localization.get('recenter'),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: recenterColor,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 8),
                        _buildLaunchPill(),
                      ],
                    ),
                  ),
                ),
                if (_recenterToastText != null && !_showLaunchConfig)
                  Positioned(
                    top: 42,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: _recenterToastOk
                                ? Colors.green[900]!.withValues(alpha: 0.9)
                                : Colors.orange[900]!.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _recenterToastOk
                                  ? Colors.greenAccent
                                  : Colors.amberAccent,
                              width: 1,
                            ),
                          ),
                          child: Text(
                            _recenterToastText!,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (_showLaunchConfig) _buildLaunchConfigPanel(),
              ],
            );
          },
        ),
      ),
    );
  }
}
