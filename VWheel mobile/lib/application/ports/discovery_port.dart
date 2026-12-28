abstract class DiscoveryPort {
  Future<void> start(void Function(String discoveredIp) onDiscovered);

  void stop();
}
