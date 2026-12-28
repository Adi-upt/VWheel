abstract class HapticsPort {
  Future<void> initialize();

  void triggerFfb(int intensity);
}
