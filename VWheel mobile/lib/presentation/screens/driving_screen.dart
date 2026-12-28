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
        body: Stack(
          children: [
            ...uiElements.map((element) {
              if (element.type == 'telemetry') {
                return Positioned(
                  left: element.x,
                  top: element.y,
                  child: ValueListenableBuilder<TelemetryFrame>(
                    valueListenable: _telemetryNotifier,
                    builder: (context, frame, _) {
                      return TelemetryDashboardWidget(
                        width: element.width,
                        height: element.height,
                        frame: frame,
                      );
                    },
                  ),
                );
              }

              return Positioned(
                left: element.x,
                top: element.y,
                child: DrivingControlElement(
                  element: element,
                  buttonNotifier: _buttonNotifiers[element.id],
                  sliderNotifier: _sliderNotifiers[element.id],
                  onButtonChanged: (pressed) {
                    _buttonNotifiers[element.id]?.value = pressed;
                    widget.sessionService.setButton(element.bindIndex, pressed);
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
              child: IgnorePointer(
                child: Center(
                  child: ValueListenableBuilder<int?>(
                    valueListenable: _pingNotifier,
                    builder: (context, pingMs, _) {
                      final text = pingMs == null
                          ? linkLabel
                          : '$linkLabel • ${pingMs}ms';
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          text,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.white60,
                            fontFamily: 'monospace',
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
