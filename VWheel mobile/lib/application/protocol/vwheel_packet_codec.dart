import 'dart:typed_data';

import '../../domain/models/wheel_input_state.dart';

class VWheelPacketCodec {
  static const int inputV1Size = 14;
  static const int ffbCommandId = 1;

  static Uint8List encodeInputV1(WheelInputState state) {
    final byteData = ByteData(inputV1Size);
    byteData.setFloat32(0, state.steeringAngle, Endian.little);
    byteData.setUint16(4, state.throttle, Endian.little);
    byteData.setUint16(6, state.brake, Endian.little);
    byteData.setUint16(8, state.clutch, Endian.little);
    byteData.setUint32(10, state.buttons, Endian.little);
    return byteData.buffer.asUint8List();
  }

  static int? decodeFfbIntensityV1(Uint8List data) {
    if (data.length >= 2 && data[0] == ffbCommandId) {
      return data[1];
    }
    return null;
  }
}
