import 'package:flutter/material.dart';

import '../../application/services/localization_service.dart';
import '../../domain/models/vwheel_element.dart';

class EditorPropertiesPanel extends StatelessWidget {
  const EditorPropertiesPanel({
    super.key,
    required this.element,
    required this.localization,
    required this.copiedWidth,
    required this.copiedHeight,
    required this.onClose,
    required this.onChanged,
    required this.onCopySize,
    required this.onPasteSize,
    required this.onDelete,
  });

  final VWheelElement element;
  final LocalizationService localization;
  final double? copiedWidth;
  final double? copiedHeight;
  final VoidCallback onClose;
  final VoidCallback onChanged;
  final VoidCallback onCopySize;
  final VoidCallback onPasteSize;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final panelAtRight = element.x < MediaQuery.of(context).size.width / 2;
    final canPaste = copiedWidth != null && copiedHeight != null;
    final isTelemetry = element.type == 'telemetry';

    return Positioned(
      left: panelAtRight ? null : 0,
      right: panelAtRight ? 0 : null,
      top: 0,
      bottom: 0,
      child: Container(
        width: 320,
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E1E).withValues(alpha: 0.95),
          border: Border(
            left: panelAtRight
                ? const BorderSide(color: Colors.greenAccent, width: 2)
                : BorderSide.none,
            right: !panelAtRight
                ? const BorderSide(color: Colors.greenAccent, width: 2)
                : BorderSide.none,
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  localization.get('properties'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.greenAccent,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white70),
                  onPressed: onClose,
                ),
              ],
            ),
            const Divider(color: Colors.white24),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!isTelemetry) ...[
                      TextFormField(
                        key: ValueKey('txt_${element.id}'),
                        initialValue: element.text,
                        decoration: InputDecoration(
                          labelText: localization.get('display_text'),
                        ),
                        onChanged: (val) {
                          element.text = val;
                          onChanged();
                        },
                      ),
                      const SizedBox(height: 15),
                    ],
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blueGrey,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          icon: const Icon(
                            Icons.copy,
                            size: 16,
                            color: Colors.white,
                          ),
                          label: Text(
                            localization.get('copy_size'),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white,
                            ),
                          ),
                          onPressed: onCopySize,
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                canPaste ? Colors.green[700] : Colors.grey[800],
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          icon: const Icon(
                            Icons.paste,
                            size: 16,
                            color: Colors.white,
                          ),
                          label: Text(
                            localization.get('paste'),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white,
                            ),
                          ),
                          onPressed: canPaste ? onPasteSize : null,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _buildSlider(
                      localization.get('width'),
                      element.width,
                      20,
                      600,
                      (v) => element.width = v,
                    ),
                    _buildSlider(
                      localization.get('height'),
                      element.height,
                      20,
                      600,
                      (v) => element.height = v,
                    ),
                    _buildSlider(
                      localization.get('pos_x'),
                      element.x,
                      0,
                      1000,
                      (v) => element.x = v,
                    ),
                    _buildSlider(
                      localization.get('pos_y'),
                      element.y,
                      0,
                      600,
                      (v) => element.y = v,
                    ),
                    if (!isTelemetry) ...[
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        key: ValueKey(element.id),
                        decoration: InputDecoration(
                          labelText: localization.get('mapping'),
                        ),
                        initialValue: element.bindIndex,
                        items: List.generate(
                          32,
                          (i) => DropdownMenuItem(
                            value: i,
                            child: Text(
                              '${localization.get('vjoy_btn')}${i + 1}',
                            ),
                          ),
                        )..addAll([
                            DropdownMenuItem(
                              value: 100,
                              child: Text(localization.get('y_axis')),
                            ),
                            DropdownMenuItem(
                              value: 101,
                              child: Text(localization.get('z_axis')),
                            ),
                            DropdownMenuItem(
                              value: 102,
                              child: Text(localization.get('rx_axis')),
                            ),
                          ]),
                        onChanged: (v) {
                          element.bindIndex = v ?? 0;
                          onChanged();
                        },
                      ),
                    ],
                    const SizedBox(height: 25),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red[800],
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: const Icon(
                        Icons.delete_forever,
                        color: Colors.white,
                      ),
                      label: Text(
                        localization.get('delete'),
                        style: const TextStyle(color: Colors.white),
                      ),
                      onPressed: onDelete,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSlider(
    String label,
    double value,
    double min,
    double max,
    void Function(double) applyValue,
  ) {
    return Row(
      children: [
        SizedBox(
          width: 55,
          child: Text(
            '$label:\n${value.toInt()}',
            style: const TextStyle(fontSize: 12),
          ),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            activeColor: Colors.white54,
            inactiveColor: Colors.white12,
            onChanged: (v) {
              applyValue(v);
              onChanged();
            },
          ),
        ),
      ],
    );
  }
}
