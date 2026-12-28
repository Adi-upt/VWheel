import 'dart:typed_data';

abstract class TransportPort {
  Future<void> connect(
    String targetIp,
    void Function(Uint8List packet) onInboundPacket,
  );

  void send(Uint8List packet);

  void disconnect();
}
