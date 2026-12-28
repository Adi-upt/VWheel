class VWheelElement {
  VWheelElement({
    required this.id,
    required this.type,
    required this.x,
    required this.y,
    this.width = 80,
    this.height = 80,
    this.text = '',
    this.bindIndex = 0,
  });

  String id;
  String type;
  double x;
  double y;
  double width;
  double height;
  String text;
  int bindIndex;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'text': text,
        'bindIndex': bindIndex,
      };

  factory VWheelElement.fromJson(Map<String, dynamic> json) {
    return VWheelElement(
      id: json['id'] as String,
      type: json['type'] as String,
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
      width: (json['width'] as num?)?.toDouble() ?? 80.0,
      height: (json['height'] as num?)?.toDouble() ?? 80.0,
      text: json['text'] as String? ?? '',
      bindIndex: json['bindIndex'] as int? ?? 0,
    );
  }
}
