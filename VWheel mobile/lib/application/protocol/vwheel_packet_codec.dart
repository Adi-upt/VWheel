import 'dart:typed_data';

import '../../domain/models/telemetry_frame.dart';
import '../../domain/models/wheel_input_state.dart';

sealed class InboundPacket {
  const InboundPacket();
}

class InboundHeartbeat extends InboundPacket {
  const InboundHeartbeat(this.timestampMs);
  final int timestampMs;
}

class InboundHaptic extends InboundPacket {
  const InboundHaptic({
    required this.source,
    required this.intensity,
    required this.durationMs,
  });

  final int source;
  final int intensity;
  final int durationMs;
}

class InboundTelemetry extends InboundPacket {
  const InboundTelemetry(this.frame);
  final TelemetryFrame frame;
}

class VWheelPacketCodec {
  static const int inputV1Size = 14;
  static const int ffbCommandId = 1;

  static const int magicByte = 0x56; // 'V'
  static const int protocolVersion2 = 0x02;
  static const int headerV2Size = 4;

  static const int msgTypeInput = 0x01;
  static const int msgTypeHeartbeat = 0x02;
  static const int msgTypeHaptic = 0x10;
  static const int msgTypeTelemetry = 0x20;

  static const int inputV2Size = 24;
  static const int heartbeatV2Size = 8;
  static const int hapticV2Size = 8;
  static const int telemetryV2Size = 32;

  static Uint8List encodeInputV1(WheelInputState state) {
    final byteData = ByteData(inputV1Size);
    byteData.setFloat32(0, state.steeringAngle, Endian.little);
    byteData.setUint16(4, state.throttle, Endian.little);
    byteData.setUint16(6, state.brake, Endian.little);
    byteData.setUint16(8, state.clutch, Endian.little);
    byteData.setUint32(10, state.buttons, Endian.little);
    return byteData.buffer.asUint8List();
  }

  static Uint8List encodeInputV2(WheelInputState state) {
    final byteData = ByteData(inputV2Size);
    byteData.setUint8(0, magicByte);
    byteData.setUint8(1, protocolVersion2);
    byteData.setUint8(2, msgTypeInput);
    byteData.setUint8(3, 0);
    byteData.setUint32(4, state.sequence, Endian.little);
    byteData.setFloat32(8, state.steeringAngle, Endian.little);
    byteData.setUint16(12, state.throttle, Endian.little);
    byteData.setUint16(14, state.brake, Endian.little);
    byteData.setUint16(16, state.clutch, Endian.little);
    byteData.setUint16(18, state.handbrake, Endian.little);
    byteData.setUint32(20, state.buttons, Endian.little);
    return byteData.buffer.asUint8List();
  }

  static Uint8List encodeHeartbeatV2(int timestampMs) {
    final byteData = ByteData(heartbeatV2Size);
    byteData.setUint8(0, magicByte);
    byteData.setUint8(1, protocolVersion2);
    byteData.setUint8(2, msgTypeHeartbeat);
    byteData.setUint8(3, 0);
    byteData.setUint32(4, timestampMs & 0xFFFFFFFF, Endian.little);
    return byteData.buffer.asUint8List();
  }

  static InboundPacket? decodeInbound(Uint8List data) {
    if (data.length >= headerV2Size &&
        data[0] == magicByte &&
        data[1] == protocolVersion2) {
      final view = ByteData.sublistView(data);
      final msgType = data[2];

      if (msgType == msgTypeHeartbeat && data.length >= heartbeatV2Size) {
        return InboundHeartbeat(view.getUint32(4, Endian.little));
      }

      if (msgType == msgTypeHaptic && data.length >= hapticV2Size) {
        return InboundHaptic(
          source: data[4],
          intensity: data[5],
          durationMs: view.getUint16(6, Endian.little),
        );
      }

      if (msgType == msgTypeTelemetry && data.length >= telemetryV2Size) {
        final frame = TelemetryFrame(
          rpm: view.getUint16(4, Endian.little),
          maxRpm: view.getUint16(6, Endian.little),
          upshiftRpm: view.getUint16(8, Endian.little),
          speedKmh: view.getUint16(10, Endian.little) / 10.0,
          gear: view.getInt8(12),
          fuelPercent: data[13],
          statusFlags: view.getUint16(14, Endian.little),
          lapDeltaMs: view.getInt32(16, Endian.little),
          tireTempC: [data[20], data[21], data[22], data[23]],
          tireWearPct: [data[24], data[25], data[26], data[27]],
        );
        return InboundTelemetry(frame);
      }

      return null;
    }

    // Legacy v1 FFB packet fallback: [1, intensity]
    final v1Intensity = decodeFfbIntensityV1(data);
    if (v1Intensity != null) {
      return InboundHaptic(source: 0, intensity: v1Intensity, durationMs: 0);
    }

    return null;
  }

  static int? decodeFfbIntensityV1(Uint8List data) {
    if (data.length >= 2 && data[0] == ffbCommandId) {
      return data[1];
    }
    return null;
  }
}
