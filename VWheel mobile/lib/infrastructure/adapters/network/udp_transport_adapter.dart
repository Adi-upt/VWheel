import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../application/ports/transport_port.dart';

class UdpTransportAdapter implements TransportPort {
  static const int serverPort = 11000;
  static const int inboundFfbPort = 11002;

  RawDatagramSocket? _sendSocket;
  RawDatagramSocket? _inboundSocket;
  InternetAddress? _pcAddress;

  @override
  Future<bool> connect(
    String targetIp,
    void Function(Uint8List packet) onInboundPacket,
  ) async {
    disconnect();
    try {
      _pcAddress = InternetAddress(targetIp);
      _sendSocket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      _inboundSocket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        inboundFfbPort,
        reuseAddress: true,
      );
      _inboundSocket!.listen(
        (RawSocketEvent event) {
          if (event != RawSocketEvent.read) return;
          while (true) {
            final dg = _inboundSocket?.receive();
            if (dg == null) break;
            if (dg.data.isNotEmpty) {
              onInboundPacket(dg.data);
            }
          }
        },
        onError: (Object e) {
          debugPrint('UDP inbound error: $e');
        },
      );
      return true;
    } catch (e) {
      debugPrint('Network error: $e');
      disconnect();
      return false;
    }
  }

  @override
  void send(Uint8List packet) {
    final socket = _sendSocket;
    final address = _pcAddress;
    if (socket == null || address == null) return;
    try {
      socket.send(packet, address, serverPort);
    } catch (e) {
      debugPrint('UDP send error: $e');
    }
  }

  @override
  void disconnect() {
    _sendSocket?.close();
    _sendSocket = null;
    _inboundSocket?.close();
    _inboundSocket = null;
    _pcAddress = null;
  }
}
