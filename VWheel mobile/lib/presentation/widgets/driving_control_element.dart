import 'dart:math';

import 'package:flutter/material.dart';

import '../../domain/models/vwheel_element.dart';

class DrivingControlElement extends StatefulWidget {
  const DrivingControlElement({
    super.key,
    required this.element,
    required this.width,
    required this.height,
    required this.buttonNotifier,
    required this.sliderNotifier,
    required this.onButtonChanged,
    required this.onSliderChanged,
    required this.onSliderReleased,
  });

  final VWheelElement element;
  final double width;
  final double height;
  final ValueNotifier<bool>? buttonNotifier;
  final ValueNotifier<double>? sliderNotifier;
  final void Function(bool isPressed) onButtonChanged;
  final void Function(double percent) onSliderChanged;
  final VoidCallback onSliderReleased;

  @override
  State<DrivingControlElement> createState() => _DrivingControlElementState();
}

class _DrivingControlElementState extends State<DrivingControlElement> {
  final Set<int> _activePointers = <int>{};
  int? _activePointerId;

  bool get _isSlider => widget.element.type == 'slider';

  double _computeSliderPercent(double localDy) {
    final safeHeight = max(1.0, widget.height);
    return (1.0 - (localDy / safeHeight)).clamp(0.0, 1.0);
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_isSlider) {
      if (_activePointerId == null) {
        _activePointerId = event.pointer;
        widget.onSliderChanged(_computeSliderPercent(event.localPosition.dy));
      }
      return;
    }

    final wasEmpty = _activePointers.isEmpty;
    _activePointers.add(event.pointer);
    if (wasEmpty) {
      widget.onButtonChanged(true);
    }
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (_isSlider && event.pointer == _activePointerId) {
      widget.onSliderChanged(_computeSliderPercent(event.localPosition.dy));
    }
  }

  void _handlePointerRelease(int pointerId) {
    if (_isSlider) {
      if (pointerId == _activePointerId) {
        _activePointerId = null;
        widget.onSliderReleased();
      }
      return;
    }

    if (_activePointers.remove(pointerId) && _activePointers.isEmpty) {
      widget.onButtonChanged(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _handlePointerDown,
      onPointerMove: _handlePointerMove,
      onPointerUp: (event) => _handlePointerRelease(event.pointer),
      onPointerCancel: (event) => _handlePointerRelease(event.pointer),
      child: _isSlider ? _buildSliderBody() : _buildButtonBody(),
    );
  }

  Widget _buildButtonBody() {
    final notifier = widget.buttonNotifier;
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
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: isPressed ? Colors.white38 : Colors.transparent,
        border: Border.all(color: Colors.white38, width: 2),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Center(
        child: Text(
          widget.element.text,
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
    final notifier = widget.sliderNotifier;
    final knobTravel = max(0.0, widget.height - 30.0);

    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: Colors.transparent,
        border: Border.all(color: Colors.white38, width: 2),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Text(
            widget.element.text,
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
                  bottom: percent * knobTravel,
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
