import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../application/services/driving_session_service.dart';
import '../../application/services/localization_service.dart';
import '../../domain/models/vwheel_element.dart';
import '../widgets/driving_control_element.dart';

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

    final targetIp = ModalRoute.of(context)?.settings.arguments as String?;
    if (targetIp != null) {
      _startSession(targetIp);
    }
  }

  Future<void> _startSession(String targetIp) async {
    final elements = await widget.sessionService.start(targetIp);
    if (!mounted) return;

    for (final el in elements) {
      if (el.type == 'slider') {
        _sliderNotifiers[el.id] = ValueNotifier<double>(0.0);
      } else {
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
          children: uiElements.map((element) {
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
          }).toList(),
        ),
      ),
    );
  }
}
