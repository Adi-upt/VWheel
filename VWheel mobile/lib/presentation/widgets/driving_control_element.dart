import 'package:flutter/material.dart';

import '../../domain/models/vwheel_element.dart';

class DrivingControlElement extends StatelessWidget {
  const DrivingControlElement({
    super.key,
    required this.element,
    required this.buttonNotifier,
    required this.sliderNotifier,
    required this.onButtonChanged,
    required this.onSliderChanged,
    required this.onSliderReleased,
  });

  final VWheelElement element;
  final ValueNotifier<bool>? buttonNotifier;
  final ValueNotifier<double>? sliderNotifier;
  final void Function(bool isPressed) onButtonChanged;
  final void Function(double percent) onSliderChanged;
  final VoidCallback onSliderReleased;

  @override
  Widget build(BuildContext context) {
    final isSlider = element.type == 'slider';

    return GestureDetector(
      onPanDown: (details) {
        if (isSlider) {
          final percent =
              (1.0 - (details.localPosition.dy / element.height)).clamp(0.0, 1.0);
          onSliderChanged(percent);
        } else {
          onButtonChanged(true);
        }
      },
      onPanUpdate: (details) {
        if (isSlider) {
          final percent =
              (1.0 - (details.localPosition.dy / element.height)).clamp(0.0, 1.0);
          onSliderChanged(percent);
        }
      },
      onPanEnd: (_) {
        if (isSlider) {
          onSliderReleased();
        } else {
          onButtonChanged(false);
        }
      },
      onPanCancel: () {
        if (isSlider) {
          onSliderReleased();
        } else {
          onButtonChanged(false);
        }
      },
      child: isSlider ? _buildSliderBody() : _buildButtonBody(),
    );
  }

  Widget _buildButtonBody() {
    final notifier = buttonNotifier;
    if (notifier == null) {
      return _buttonContainer(false);
    }

    return ValueListenableBuilder<bool>(
      valueListenable: notifier,
      builder: (context, isPressed, _) => _buttonContainer(isPressed),
    );
  }

  Widget _buttonContainer(bool isPressed) {
    return Container(
      width: element.width,
      height: element.height,
      decoration: BoxDecoration(
        color: isPressed ? Colors.white38 : Colors.transparent,
        border: Border.all(color: Colors.white38, width: 2),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Center(
        child: Text(
          element.text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white70,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),
    );
  }

  Widget _buildSliderBody() {
    final notifier = sliderNotifier;
    return Container(
      width: element.width,
      height: element.height,
      decoration: BoxDecoration(
        color: Colors.transparent,
        border: Border.all(color: Colors.white38, width: 2),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Text(
            element.text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white70,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          if (notifier != null)
            ValueListenableBuilder<double>(
              valueListenable: notifier,
              builder: (context, percent, _) {
                return Positioned(
                  bottom: percent * (element.height - 30),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: const BoxDecoration(
                      color: Colors.greenAccent,
                      shape: BoxShape.circle,
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
