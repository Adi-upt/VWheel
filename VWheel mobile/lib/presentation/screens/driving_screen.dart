import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../application/services/driving_session_service.dart';
import '../../application/services/localization_service.dart';
import '../../domain/enums/connection_mode.dart';
import '../../domain/models/driving_route_args.dart';
import '../../domain/models/telemetry_frame.dart';
import '../../domain/models/vwheel_element.dart';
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

  ConnectionMode _activeMode = ConnectionMode.wifi;
  bool _initialized = false;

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

  @override
  void dispose() {
    widget.sessionService.dispose();
    _telemetryNotifier.dispose();
    _pingNotifier.dispose();
    _angleDegNotifier.dispose();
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
                        Listener(
                          behavior: HitTestBehavior.opaque,
                          onPointerDown: (_) =>
                              widget.sessionService.recenterSteering(),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.cyanAccent.withValues(alpha: 0.45),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.center_focus_strong,
                                  size: 13,
                                  color: Colors.cyanAccent,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  widget.localization.get('recenter'),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.cyanAccent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
