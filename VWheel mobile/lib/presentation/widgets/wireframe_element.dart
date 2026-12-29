import 'dart:math';

import 'package:flutter/material.dart';

import '../../domain/models/vwheel_element.dart';
import 'telemetry_dashboard_widget.dart';

class WireframeElement extends StatelessWidget {
  const WireframeElement({
    super.key,
    required this.element,
    required this.width,
    required this.height,
    this.isSelected = false,
  });

  final VWheelElement element;
  final double width;
  final double height;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    if (element.type == 'telemetry') {
      return TelemetryDashboardWidget.preview(
        width: width,
        height: height,
        isSelected: isSelected,
      );
    }

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.transparent,
        border: Border.all(
          color: isSelected ? Colors.greenAccent : Colors.white38,
          width: 2,
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Text(
            element.text,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected ? Colors.greenAccent : Colors.white54,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          if (element.type == 'slider')
            Positioned(
              bottom: max(0.0, (height / 2) - 15),
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.greenAccent.withValues(alpha: 0.5)
                      : Colors.white24,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
