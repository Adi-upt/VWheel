enum ConnectionMode {
  auto('auto'),
  wifi('wifi'),
  usb('usb');

  const ConnectionMode(this.code);
  final String code;

  static ConnectionMode fromCode(String? raw) {
    return switch (raw) {
      'wifi' => ConnectionMode.wifi,
      'usb' => ConnectionMode.usb,
      _ => ConnectionMode.auto,
    };
  }
}
