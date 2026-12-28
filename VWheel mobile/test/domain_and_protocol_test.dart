import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vwheel_mobile/application/protocol/vwheel_packet_codec.dart';
import 'package:vwheel_mobile/domain/enums/connection_mode.dart';
import 'package:vwheel_mobile/domain/models/vwheel_element.dart';
import 'package:vwheel_mobile/domain/models/wheel_input_state.dart';
import 'package:vwheel_mobile/domain/states/connection_state.dart';
import 'package:vwheel_mobile/domain/strategies/steering_strategy.dart';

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
    test('JSON roundtrip preserves fields and handles int coordinates', () {
      final decoded = VWheelElement.fromJson({
        'id': 'btn1',
        'type': 'button',
        'x': 120,
        'y': 45,
        'width': 90,
        'height': 60,
        'text': 'UPSHIFT',
        'bindIndex': 5,
      });

      final json = decoded.toJson();
      expect(json['id'], 'btn1');
      expect(json['x'], 120.0);
      expect(json['y'], 45.0);
      expect(json['width'], 90.0);
      expect(json['height'], 60.0);
      expect(json['text'], 'UPSHIFT');
      expect(json['bindIndex'], 5);
    });
  });

  group('VWheelPacketCodec', () {
    test('encodeInputV1 writes exact 14-byte little-endian packet', () {
      final bytes = VWheelPacketCodec.encodeInputV1(
        const WheelInputState(
          steeringAngle: -45.5,
          throttle: 12000,
          brake: 5000,
          clutch: 3000,
          buttons: 0x80000005,
        ),
      );

      expect(bytes.length, 14);
      final data = ByteData.sublistView(bytes);
      expect(data.getFloat32(0, Endian.little), closeTo(-45.5, 0.001));
      expect(data.getUint16(4, Endian.little), 12000);
      expect(data.getUint16(6, Endian.little), 5000);
      expect(data.getUint16(8, Endian.little), 3000);
      expect(data.getUint32(10, Endian.little), 0x80000005);
    });

    test('decodeFfbIntensityV1 parses cmd 1 and ignores unknown commands', () {
      expect(
        VWheelPacketCodec.decodeFfbIntensityV1(Uint8List.fromList([1, 210])),
        210,
      );
      expect(
        VWheelPacketCodec.decodeFfbIntensityV1(Uint8List.fromList([2, 100])),
        isNull,
      );
      expect(
        VWheelPacketCodec.decodeFfbIntensityV1(Uint8List.fromList([1])),
        isNull,
      );
    });
  });
}
