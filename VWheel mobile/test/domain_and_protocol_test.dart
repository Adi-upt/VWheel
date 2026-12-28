import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vwheel_mobile/application/protocol/vwheel_packet_codec.dart';
import 'package:vwheel_mobile/domain/enums/connection_mode.dart';
import 'package:vwheel_mobile/domain/models/telemetry_frame.dart';
import 'package:vwheel_mobile/domain/models/vwheel_element.dart';
import 'package:vwheel_mobile/domain/models/wheel_input_state.dart';
import 'package:vwheel_mobile/domain/states/connection_state.dart';
import 'package:vwheel_mobile/domain/strategies/haptic_pulse_strategy.dart';
import 'package:vwheel_mobile/domain/strategies/steering_strategy.dart';
import 'package:vwheel_mobile/presentation/widgets/driving_control_element.dart';
import 'package:vwheel_mobile/presentation/widgets/telemetry_dashboard_widget.dart';

void main() {
  group('SteeringStrategy', () {
    test('AccelerometerStrategy computes expected angle and clamps', () {
      final strategy = AccelerometerSteeringStrategy();
      expect(strategy.computeFromAccelerometer(10, 0, 0), closeTo(0.0, 0.01));
      expect(strategy.computeFromAccelerometer(0, 10, 0), closeTo(90.0, 0.01));
      expect(strategy.computeFromAccelerometer(0, -10, 0), closeTo(-90.0, 0.01));
    });

    test('GyroscopeStrategy integrates rate and clamps to [-180, 180]', () {
      final strategy = GyroscopeSteeringStrategy();
      final angle = strategy.computeFromGyroscope(pi / 2, 1.0); // 90 deg
      expect(angle, closeTo(90.0, 0.01));

      final clamped = strategy.computeFromGyroscope(pi, 2.0);
      expect(clamped, 180.0);
    });

    test('ComplementaryFusionStrategy blends gyro and accel', () {
      final strategy = ComplementaryFusionStrategy(alpha: 0.85);
      strategy.computeFromAccelerometer(0, 10, 0); // 90 deg accel target
      final blended = strategy.computeFromGyroscope(0.0, 0.01);
      expect(blended, closeTo(13.5, 0.01));
    });

    test('GyroscopeStrategy supports 900 degree lock-to-lock and recenter', () {
      final strategy = GyroscopeSteeringStrategy(maxRotationDegrees: 900.0);
      strategy.computeFromGyroscope(pi * 2, 1.0); // 360 deg
      expect(strategy.currentAngle, closeTo(360.0, 0.01));

      strategy.computeFromGyroscope(pi, 1.0); // 540 deg -> clamped to 450
      expect(strategy.currentAngle, closeTo(450.0, 0.01));

      strategy.recenter();
      expect(strategy.currentAngle, 0.0);
    });

    test('QuaternionSteeringStrategy captures reference, unwraps past 180, handles double cover, and recenters', () {
      final strategy = QuaternionSteeringStrategy(maxRotationDegrees: 900.0);

      // Non-finite and zero quaternions ignored safely.
      expect(strategy.computeFromQuaternion(double.nan, 0, 0, 1), 0.0);
      expect(strategy.computeFromQuaternion(0, 0, 0, 0), 0.0);

      List<double> qz(double deg) {
        final half = deg * pi / 360.0;
        return [0.0, 0.0, sin(half), cos(half)];
      }

      // First valid sample establishes reference at 0 deg.
      var q = qz(0);
      expect(strategy.computeFromQuaternion(q[0], q[1], q[2], q[3]), 0.0);

      // Step up past +180 deg to +450 deg in 60-deg increments.
      for (final deg in [60.0, 120.0, 180.0, 240.0, 300.0, 360.0, 420.0]) {
        q = qz(deg);
        expect(
          strategy.computeFromQuaternion(q[0], q[1], q[2], q[3]),
          closeTo(deg, 0.05),
        );
      }

      // Double-cover sign flip (-q == q) must remain continuous at +420 deg.
      q = qz(420.0);
      expect(
        strategy.computeFromQuaternion(-q[0], -q[1], -q[2], -q[3]),
        closeTo(420.0, 0.05),
      );

      // Exceeding half-lock (450 deg) clamps cleanly.
      q = qz(480.0);
      expect(strategy.computeFromQuaternion(q[0], q[1], q[2], q[3]), closeTo(450.0, 0.05));

      // Recenter uses last sample as new zero.
      strategy.recenter();
      expect(strategy.currentAngle, 0.0);
      q = qz(480.0);
      expect(strategy.computeFromQuaternion(q[0], q[1], q[2], q[3]), closeTo(0.0, 0.05));
    });
  });

  group('AppConnectionState', () {
    test('SearchingConnectionState is not ready', () {
      const state = SearchingConnectionState();
      expect(state.isReady, isFalse);
      expect(state.targetIp, isNull);
    });

    test('ReadyConnectionState exposes ip and mode', () {
      const state = ReadyConnectionState(
        ip: '192.168.1.42',
        mode: ConnectionMode.wifi,
      );
      expect(state.isReady, isTrue);
      expect(state.targetIp, '192.168.1.42');
      expect(state.mode, ConnectionMode.wifi);
    });
  });

  group('VWheelElement', () {
    test('JSON roundtrip preserves normalized fields and auto-detects legacy pixel layouts', () {
      final legacy = VWheelElement.fromJson({
        'id': 'btn1',
        'type': 'button',
        'x': 120,
        'y': 45,
        'width': 90,
        'height': 60,
        'text': 'UPSHIFT',
        'bindIndex': 5,
      });

      expect(legacy.isNormalized, isFalse);
      final normalized = legacy.toNormalized(800, 400);
      expect(normalized.isNormalized, isTrue);
      expect(normalized.x, closeTo(120 / 800, 0.0001));
      expect(normalized.y, closeTo(45 / 400, 0.0001));
      expect(normalized.width, closeTo(90 / 800, 0.0001));
      expect(normalized.height, closeTo(60 / 400, 0.0001));

      final json = normalized.toJson();
      expect(json['normalized'], isTrue);
      final restored = VWheelElement.fromJson(json);
      expect(restored.isNormalized, isTrue);
      expect(restored.text, 'UPSHIFT');
      expect(restored.bindIndex, 5);

      final oversize = VWheelElement(
        id: 'big',
        type: 'button',
        x: 0.9,
        y: 0.9,
        width: 1.5,
        height: 0.01,
      )..clampNormalized();
      expect(oversize.width, 1.0);
      expect(oversize.height, VWheelElement.minNormalizedHeight);
      expect(oversize.x, 0.0);
      expect(oversize.y, closeTo(0.9, 0.0001));
    });
  });

  group('VWheelPacketCodec v2', () {
    test('encodeInputV2 writes exact 24-byte little-endian packet', () {
      final bytes = VWheelPacketCodec.encodeInputV2(
        const WheelInputState(
          sequence: 99,
          steeringAngle: -45.5,
          throttle: 12000,
          brake: 5000,
          clutch: 3000,
          handbrake: 8000,
          buttons: 0x80000005,
        ),
      );

      expect(bytes.length, 24);
      final data = ByteData.sublistView(bytes);
      expect(data.getUint8(0), 0x56);
      expect(data.getUint8(1), 0x02);
      expect(data.getUint8(2), 0x01);
      expect(data.getUint32(4, Endian.little), 99);
      expect(data.getFloat32(8, Endian.little), closeTo(-45.5, 0.001));
      expect(data.getUint16(12, Endian.little), 12000);
      expect(data.getUint16(14, Endian.little), 5000);
      expect(data.getUint16(16, Endian.little), 3000);
      expect(data.getUint16(18, Endian.little), 8000);
      expect(data.getUint32(20, Endian.little), 0x80000005);
    });

    test('decodeInbound parses Heartbeat, Haptic, Telemetry, and v1 FFB', () {
      final hb = VWheelPacketCodec.encodeHeartbeatV2(4321);
      final decodedHb = VWheelPacketCodec.decodeInbound(hb);
      expect(decodedHb, isA<InboundHeartbeat>());
      expect((decodedHb as InboundHeartbeat).timestampMs, 4321);

      final hapticBytes = Uint8List.fromList([0x56, 0x02, 0x10, 0, 2, 200, 30, 0]);
      final decodedHaptic = VWheelPacketCodec.decodeInbound(hapticBytes);
      expect(decodedHaptic, isA<InboundHaptic>());
      expect((decodedHaptic as InboundHaptic).source, 2);
      expect(decodedHaptic.intensity, 200);
      expect(decodedHaptic.durationMs, 30);

      final tel = ByteData(32);
      tel.setUint8(0, 0x56);
      tel.setUint8(1, 0x02);
      tel.setUint8(2, 0x20);
      tel.setUint16(4, 7200, Endian.little);
      tel.setUint16(6, 8500, Endian.little);
      tel.setUint16(8, 8000, Endian.little);
      tel.setUint16(10, 1856, Endian.little);
      tel.setInt8(12, 3);
      tel.setUint8(13, 45);
      tel.setUint16(14, TelemetryFrame.flagPitLimiter | TelemetryFrame.flagAbsActive, Endian.little);
      final decodedTel = VWheelPacketCodec.decodeInbound(tel.buffer.asUint8List());
      expect(decodedTel, isA<InboundTelemetry>());
      final frame = (decodedTel as InboundTelemetry).frame;
      expect(frame.rpm, 7200);
      expect(frame.gearLabel, '3');
      expect(frame.speedKmh, closeTo(185.6, 0.01));
      expect(frame.pitLimiter, isTrue);
      expect(frame.absActive, isTrue);
      expect(frame.tcActive, isFalse);

      final legacy = VWheelPacketCodec.decodeInbound(Uint8List.fromList([1, 150]));
      expect(legacy, isA<InboundHaptic>());
      expect((legacy as InboundHaptic).intensity, 150);
    });
  });

  group('TelemetryFrame', () {
    test('computes gear label, shift lights, and redline flash accurately', () {
      const rev = TelemetryFrame(rpm: 2000, maxRpm: 8000, gear: -1);
      expect(rev.gearLabel, 'R');
      expect(rev.litLeds(), 0);

      const high = TelemetryFrame(rpm: 8100, maxRpm: 8500, upshiftRpm: 8000, gear: 5);
      expect(high.gearLabel, '5');
      expect(high.isRedlineFlash, isTrue);
      expect(high.litLeds(), 15);
    });
  });

  testWidgets('TelemetryDashboardWidget displays gear, speed, RPM, and badges', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TelemetryDashboardWidget(
            width: 280,
            height: 130,
            frame: TelemetryFrame(
              rpm: 7400,
              maxRpm: 8500,
              upshiftRpm: 8100,
              speedKmh: 212.0,
              gear: 4,
              statusFlags: TelemetryFrame.flagPitLimiter | TelemetryFrame.flagDrsActive,
            ),
          ),
        ),
      ),
    );

    expect(find.text('4'), findsOneWidget);
    expect(find.text('212 km/h'), findsOneWidget);
    expect(find.text('7400 RPM'), findsOneWidget);
    expect(find.text('PIT'), findsOneWidget);
    expect(find.text('DRS'), findsOneWidget);
  });

  group('AdaptivePhoneHapticStrategy', () {
    test('suppresses rapid spam during cooldown, allows override and post-cooldown pulse', () {
      final strategy = AdaptivePhoneHapticStrategy();

      final first = strategy.evaluate(intensity: 60, nowMs: 1000);
      expect(first, isNotNull);
      expect(first!.durationMs, 20);
      expect(first.cooldownMs, 55);

      // 15ms later: suppressed by cooldown
      expect(strategy.evaluate(intensity: 65, nowMs: 1015), isNull);

      // 40ms later with sharp major impact (+140 jump, >=160): override allowed
      final override = strategy.evaluate(intensity: 200, nowMs: 1040);
      expect(override, isNotNull);
      expect(override!.durationMs, 95);
      expect(override.amplitude, 255);

      // 50ms after heavy hit: still suppressed by 140ms cooldown
      expect(strategy.evaluate(intensity: 220, nowMs: 1090), isNull);

      // After cooldown elapsed: next pulse allowed
      final afterCooldown = strategy.evaluate(intensity: 120, nowMs: 1185);
      expect(afterCooldown, isNotNull);
      expect(afterCooldown!.durationMs, 40);
    });
  });

  testWidgets('DrivingControlElement supports simultaneous raw multi-touch', (tester) async {
    bool buttonState = false;
    double pedalValue = 0.0;
    final buttonNotifier = ValueNotifier<bool>(false);
    final sliderNotifier = ValueNotifier<double>(0.0);
    addTearDown(buttonNotifier.dispose);
    addTearDown(sliderNotifier.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              Positioned(
                left: 20,
                top: 20,
                child: DrivingControlElement(
                  element: VWheelElement(
                    id: 'shift',
                    type: 'button',
                    x: 0.02,
                    y: 0.05,
                    width: 0.15,
                    height: 0.25,
                    text: 'SHIFT',
                  ),
                  width: 100,
                  height: 100,
                  buttonNotifier: buttonNotifier,
                  sliderNotifier: null,
                  onButtonChanged: (p) {
                    buttonState = p;
                    buttonNotifier.value = p;
                  },
                  onSliderChanged: (_) {},
                  onSliderReleased: () {},
                ),
              ),
              Positioned(
                left: 200,
                top: 20,
                child: DrivingControlElement(
                  element: VWheelElement(
                    id: 'gas',
                    type: 'slider',
                    x: 0.25,
                    y: 0.05,
                    width: 0.15,
                    height: 0.50,
                    text: 'GAS',
                  ),
                  width: 100,
                  height: 200,
                  buttonNotifier: null,
                  sliderNotifier: sliderNotifier,
                  onButtonChanged: (_) {},
                  onSliderChanged: (v) {
                    pedalValue = v;
                    sliderNotifier.value = v;
                  },
                  onSliderReleased: () {
                    pedalValue = 0.0;
                    sliderNotifier.value = 0.0;
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final shiftGesture = await tester.startGesture(const Offset(70, 70), pointer: 1);
    expect(buttonState, isTrue);

    final gasGesture = await tester.startGesture(const Offset(250, 120), pointer: 2);
    expect(pedalValue, closeTo(0.5, 0.02));
    expect(buttonState, isTrue);

    await gasGesture.moveTo(const Offset(250, 40));
    expect(pedalValue, closeTo(0.9, 0.02));
    expect(buttonState, isTrue);

    await shiftGesture.up();
    expect(buttonState, isFalse);
    expect(pedalValue, closeTo(0.9, 0.02));

    await gasGesture.up();
    expect(pedalValue, 0.0);
  });
}
