import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../../../application/ports/transport_port.dart';

class TcpTransportAdapter implements TransportPort {
  static const int serverPort = 11000;
  static const int _maxFrameSize = 256;

  Socket? _socket;
  StreamSubscription<Uint8List>? _subscription;
  final BytesBuilder _rxBuffer = BytesBuilder(copy: false);

  @override
  Future<bool> connect(
    String targetIp,
    void Function(Uint8List packet) onInboundPacket,
  ) async {
    disconnect();
    try {
      final socket = await Socket.connect(
        targetIp,
        serverPort,
        timeout: const Duration(seconds: 2),
      );
      socket.setOption(SocketOption.tcpNoDelay, true);
      socket.done.catchError((Object _) {});
      _socket = socket;

      _subscription = socket.listen(
        (chunk) {
          _rxBuffer.add(chunk);
          _drainFrames(onInboundPacket);
        },
        onError: (Object e) {
          debugPrint('TCP transport error: $e');
          disconnect();
        },
        onDone: disconnect,
        cancelOnError: true,
      );
      return true;
    } catch (e) {
      debugPrint('TCP connect error: $e');
      disconnect();
      return false;
    }
  }

  @override
  void send(Uint8List packet) {
    final socket = _socket;
    if (socket == null) return;

    final framed = Uint8List(2 + packet.length);
    final header = ByteData.sublistView(framed, 0, 2);
    header.setUint16(0, packet.length, Endian.little);
    framed.setRange(2, framed.length, packet);

    try {
      socket.add(framed);
    } catch (e) {
      debugPrint('TCP send error: $e');
      disconnect();
    }
  }

  @override
  void disconnect() {
    _subscription?.cancel();
    _subscription = null;
    try {
      _socket?.destroy();
    } catch (_) {}
    _socket = null;
    _rxBuffer.clear();
  }

  void _drainFrames(void Function(Uint8List packet) onInboundPacket) {
    while (true) {
      final current = _rxBuffer.takeBytes();
      if (current.length < 2) {
        if (current.isNotEmpty) _rxBuffer.add(current);
        return;
      }

      final length =
          ByteData.sublistView(current, 0, 2).getUint16(0, Endian.little);
      if (length == 0) {
        if (current.length > 2) _rxBuffer.add(current.sublist(2));
        continue;
      }
      if (length > _maxFrameSize) {
        disconnect();
        return;
      }
      if (current.length < 2 + length) {
        _rxBuffer.add(current);
        return;
      }

      final payload = Uint8List.fromList(current.sublist(2, 2 + length));
      if (current.length > 2 + length) {
        _rxBuffer.add(current.sublist(2 + length));
      }

      onInboundPacket(payload);
    }
  }
}
