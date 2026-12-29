abstract class DiscoveryPort {
  Future<void> start(void Function(String discoveredIp) onDiscovered);

  Future<bool> probeUsbAdb();

  void stop();
}
