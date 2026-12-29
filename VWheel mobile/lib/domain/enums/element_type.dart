enum ElementType {
  button('button'),
  slider('slider'),
  telemetry('telemetry');

  const ElementType(this.value);
  final String value;

  static ElementType fromValue(String raw) {
    return switch (raw) {
      'slider' => ElementType.slider,
      'telemetry' => ElementType.telemetry,
      _ => ElementType.button,
    };
  }
}
