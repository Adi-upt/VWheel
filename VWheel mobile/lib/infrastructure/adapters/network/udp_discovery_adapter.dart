import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../application/ports/discovery_port.dart';

class UdpDiscoveryAdapter implements DiscoveryPort {
  static const int beaconPort = 11001;
  static const int usbAdbTcpPort = 11000;
  static const String expectedBeaconMessage = 'VWHEEL_SERVER';

  RawDatagramSocket? _socket;

  @override
  Future<void> start(void Function(String discoveredIp) onDiscovered) async {
    stop();
    try {
      _socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        beaconPort,
        reuseAddress: true,
      );
      _socket!.broadcastEnabled = true;
      _socket!.listen((RawSocketEvent event) {
        if (event != RawSocketEvent.read) return;
        final dg = _socket?.receive();
        if (dg == null) return;
        try {
          final msg = utf8.decode(dg.data);
          if (msg == expectedBeaconMessage) {
            onDiscovered(dg.address.address);
          }
        } catch (_) {}
      });
    } catch (e) {
      debugPrint('Radar error: $e');
    }
  }

  @override
  Future<bool> probeUsbAdb() async {
    Socket? socket;
    try {
      socket = await Socket.connect(
        '127.0.0.1',
        usbAdbTcpPort,
        timeout: const Duration(milliseconds: 250),
      );
      socket.destroy();
      return true;
    } catch (_) {
      socket?.destroy();
      return false;
    }
  }

  @override
  void stop() {
    _socket?.close();
    _socket = null;
  }
}
