import 'dart:math';

class VWheelElement {
  VWheelElement({
    required this.id,
    required this.type,
    required this.x,
    required this.y,
    this.width = 0.11,
    this.height = 0.20,
    this.text = '',
    this.bindIndex = 0,
    this.isNormalized = true,
  });

  static const double minNormalizedWidth = 0.04;
  static const double minNormalizedHeight = 0.05;

  String id;
  String type;
  double x;
  double y;
  double width;
  double height;
  String text;
  int bindIndex;
  bool isNormalized;

  void clampNormalized() {
    width = width.clamp(minNormalizedWidth, 1.0);
    height = height.clamp(minNormalizedHeight, 1.0);
    final maxX = (1.0 - width).clamp(0.0, 1.0);
    final maxY = (1.0 - height).clamp(0.0, 1.0);
    x = x.clamp(0.0, maxX);
    y = y.clamp(0.0, maxY);
  }

  VWheelElement toNormalized(double referenceWidth, double referenceHeight) {
    final copy = VWheelElement(
      id: id,
      type: type,
      x: x,
      y: y,
      width: width,
      height: height,
      text: text,
      bindIndex: bindIndex,
      isNormalized: true,
    );

    if (!isNormalized) {
      final safeW = referenceWidth > 100 ? referenceWidth : 800.0;
      final safeH = referenceHeight > 100 ? referenceHeight : 400.0;
      copy.x = x / safeW;
      copy.y = y / safeH;
      copy.width = width / safeW;
      copy.height = height / safeH;
    }

    copy.clampNormalized();
    return copy;
  }

  ({double left, double top, double width, double height}) toPixels(
    double canvasWidth,
    double canvasHeight,
  ) {
    if (isNormalized) {
      return (
        left: x * canvasWidth,
        top: y * canvasHeight,
        width: width * canvasWidth,
        height: height * canvasHeight,
      );
    }

    final normalized = toNormalized(
      max(canvasWidth, canvasHeight),
      min(canvasWidth, canvasHeight),
    );
    return (
      left: normalized.x * canvasWidth,
      top: normalized.y * canvasHeight,
      width: normalized.width * canvasWidth,
      height: normalized.height * canvasHeight,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'text': text,
        'bindIndex': bindIndex,
        'normalized': isNormalized,
      };

  factory VWheelElement.fromJson(Map<String, dynamic> json) {
    final x = (json['x'] as num).toDouble();
    final y = (json['y'] as num).toDouble();
    final width = (json['width'] as num?)?.toDouble() ?? 80.0;
    final height = (json['height'] as num?)?.toDouble() ?? 80.0;
    final rawNormalized = json['normalized'];
    final isNormalized = rawNormalized is bool
        ? rawNormalized
        : !(x > 1.5 || y > 1.5 || width > 1.5 || height > 1.5);

    return VWheelElement(
      id: json['id'] as String,
      type: json['type'] as String,
      x: x,
      y: y,
      width: width,
      height: height,
      text: json['text'] as String? ?? '',
      bindIndex: json['bindIndex'] as int? ?? 0,
      isNormalized: isNormalized,
    );
  }
}
