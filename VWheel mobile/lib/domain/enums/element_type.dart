enum ElementType {
  button('button'),
  slider('slider');

  const ElementType(this.value);
  final String value;

  static ElementType fromValue(String raw) {
    return raw == 'slider' ? ElementType.slider : ElementType.button;
  }
}
