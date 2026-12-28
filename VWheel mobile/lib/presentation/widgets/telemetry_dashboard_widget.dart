import 'package:flutter/material.dart';

import '../../domain/models/telemetry_frame.dart';

class TelemetryDashboardWidget extends StatelessWidget {
  const TelemetryDashboardWidget({
    super.key,
    required this.width,
    required this.height,
    required this.frame,
    this.isSelected = false,
  });

  factory TelemetryDashboardWidget.preview({
    Key? key,
    required double width,
    required double height,
    bool isSelected = false,
  }) {
    return TelemetryDashboardWidget(
      key: key,
      width: width,
      height: height,
      isSelected: isSelected,
      frame: const TelemetryFrame(
        rpm: 7450,
        maxRpm: 8500,
        upshiftRpm: 8100,
        speedKmh: 184.0,
        gear: 3,
      ),
    );
  }

  static const int _ledCount = 15;

  final double width;
  final double height;
  final TelemetryFrame frame;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final litCount = frame.litLeds(count: _ledCount);
    final borderColor = _resolveBorderColor();

    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF101216).withValues(alpha: 0.92),
        border: Border.all(
          color: borderColor,
          width: isSelected || frame.yellowFlag || frame.blueFlag ? 2.5 : 1.5,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          _buildShiftLights(litCount),
          const SizedBox(height: 6),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  flex: 2,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: Text(
                      frame.gearLabel,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: frame.isRedlineFlash
                            ? Colors.redAccent
                            : Colors.white,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${frame.speedKmh.round()} km/h',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Colors.cyanAccent,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${frame.rpm} RPM',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.white70,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      _buildStatusBadges(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShiftLights(int litCount) {
    return SizedBox(
      height: (height * 0.14).clamp(8.0, 16.0),
      child: Row(
        children: List.generate(_ledCount, (index) {
          final isLit = index < litCount;
          final Color baseColor;
          if (frame.isRedlineFlash) {
            baseColor = Colors.cyanAccent;
          } else if (index < 5) {
            baseColor = Colors.greenAccent;
          } else if (index < 10) {
            baseColor = Colors.amberAccent;
          } else {
            baseColor = Colors.redAccent;
          }

          return Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                color: isLit ? baseColor : baseColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildStatusBadges() {
    final badges = <Widget>[];
    if (frame.pitLimiter) {
      badges.add(_badge('PIT', Colors.orangeAccent));
    }
    if (frame.absActive) {
      badges.add(_badge('ABS', Colors.amberAccent));
    }
    if (frame.tcActive) {
      badges.add(_badge('TC', Colors.lightBlueAccent));
    }
    if (frame.drsActive) {
      badges.add(_badge('DRS', Colors.greenAccent));
    } else if (frame.drsAvailable) {
      badges.add(_badge('DRS', Colors.green.withValues(alpha: 0.65)));
    }

    if (badges.isEmpty) {
      return const SizedBox.shrink();
    }

    return Wrap(
      spacing: 4,
      runSpacing: 2,
      alignment: WrapAlignment.end,
      children: badges,
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w900,
          color: Colors.black,
        ),
      ),
    );
  }

  Color _resolveBorderColor() {
    if (isSelected) return Colors.greenAccent;
    if (frame.yellowFlag) return Colors.amberAccent;
    if (frame.blueFlag) return Colors.blueAccent;
    return Colors.white24;
  }
}
