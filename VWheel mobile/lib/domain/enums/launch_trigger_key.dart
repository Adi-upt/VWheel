enum LaunchTriggerKey {
  none('none'),
  volumeDown('volume_down'),
  volumeUp('volume_up');

  const LaunchTriggerKey(this.code);
  final String code;

  static LaunchTriggerKey fromCode(String? code) {
    return switch (code) {
      'volume_up' => LaunchTriggerKey.volumeUp,
      'volume_down' => LaunchTriggerKey.volumeDown,
      'none' => LaunchTriggerKey.none,
      _ => LaunchTriggerKey.volumeDown,
    };
  }
}
