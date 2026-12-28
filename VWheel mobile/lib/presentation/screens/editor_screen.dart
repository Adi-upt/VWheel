import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../application/ports/storage_port.dart';
import '../../application/services/localization_service.dart';
import '../../domain/models/vwheel_element.dart';
import '../widgets/editor_properties_panel.dart';
import '../widgets/wireframe_element.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({
    super.key,
    required this.storage,
    required this.localization,
  });

  final StoragePort storage;
  final LocalizationService localization;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  List<VWheelElement> uiElements = [];
  int activeSlot = 1;
  VWheelElement? selectedElement;
  double? copiedWidth;
  double? copiedHeight;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _loadLayout();
  }

  Future<void> _loadLayout() async {
    final settings = await widget.storage.loadSettings();
    final elements = await widget.storage.loadLayout(settings.activeSlot);
    if (!mounted) return;
    setState(() {
      activeSlot = settings.activeSlot;
      uiElements = elements;
    });
  }

  Future<void> _saveLayout() async {
    await widget.storage.saveLayout(activeSlot, uiElements);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${widget.localization.get('saved_slot')}$activeSlot'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _exportLayout() {
    final jsonLayout = jsonEncode(uiElements.map((e) => e.toJson()).toList());
    Clipboard.setData(ClipboardData(text: jsonLayout));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(widget.localization.get('copied'))),
    );
  }

  void _importLayout() {
    final importCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(widget.localization.get('import_json')),
          content: TextField(
            controller: importCtrl,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: widget.localization.get('paste_json'),
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(widget.localization.get('cancel')),
            ),
            ElevatedButton(
              onPressed: () {
                try {
                  final decoded = jsonDecode(importCtrl.text) as List<dynamic>;
                  setState(() {
                    uiElements = decoded
                        .map(
                          (item) => VWheelElement.fromJson(
                            item as Map<String, dynamic>,
                          ),
                        )
                        .toList();
                    selectedElement = null;
                  });
                  Navigator.pop(context);
                  _saveLayout();
                } catch (_) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(widget.localization.get('invalid_json')),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              child: Text(widget.localization.get('import')),
            ),
          ],
        );
      },
    ).whenComplete(importCtrl.dispose);
  }

  void _addElement(String type) {
    setState(() {
      final newElement = VWheelElement(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        type: type,
        x: 200,
        y: 100,
        width: type == 'telemetry' ? 280 : 80,
        height: type == 'telemetry' ? 130 : (type == 'slider' ? 200 : 80),
        text: type == 'button' ? 'BTN' : '',
      );
      uiElements.add(newElement);
      selectedElement = newElement;
    });
  }

  @override
  Widget build(BuildContext context) {
    final selected = selectedElement;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
          SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
        }
      },
      child: Scaffold(
      floatingActionButton: selected != null
          ? null
          : Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FloatingActionButton.extended(
                  heroTag: 'b1',
                  onPressed: () => _addElement('button'),
                  icon: const Icon(Icons.crop_square),
                  label: Text(widget.localization.get('button')),
                ),
                const SizedBox(height: 8),
                FloatingActionButton.extended(
                  heroTag: 'b2',
                  onPressed: () => _addElement('slider'),
                  icon: const Icon(Icons.tune),
                  label: Text(widget.localization.get('pedal')),
                ),
                const SizedBox(height: 8),
                FloatingActionButton.extended(
                  heroTag: 'b3',
                  onPressed: () => _addElement('telemetry'),
                  icon: const Icon(Icons.speed),
                  label: Text(widget.localization.get('telemetry')),
                ),
              ],
            ),
      body: Stack(
        children: [
          GestureDetector(
            onTap: () => setState(() => selectedElement = null),
            child: Container(color: Colors.transparent),
          ),
          ...uiElements.map((element) {
            final isSelected = selectedElement == element;
            return Positioned(
              left: element.x,
              top: element.y,
              child: GestureDetector(
                onPanUpdate: (details) {
                  setState(() {
                    element.x += details.delta.dx;
                    element.y += details.delta.dy;
                    selectedElement = element;
                  });
                },
                onTap: () => setState(() => selectedElement = element),
                child: WireframeElement(
                  element: element,
                  isSelected: isSelected,
                ),
              ),
            );
          }),
          Positioned(
            left: 20,
            top: 20,
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.arrow_back,
                    color: Colors.white,
                    size: 30,
                  ),
                  onPressed: () {
                    SystemChrome.setPreferredOrientations([
                      DeviceOrientation.portraitUp,
                    ]);
                    SystemChrome.setEnabledSystemUIMode(
                      SystemUiMode.edgeToEdge,
                    );
                    Navigator.pop(context);
                  },
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${widget.localization.get('editing_slot')}$activeSlot',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            right: 20,
            top: 20,
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.download,
                    color: Colors.blueAccent,
                    size: 30,
                  ),
                  tooltip: widget.localization.get('import_json'),
                  onPressed: _importLayout,
                ),
                IconButton(
                  icon: const Icon(
                    Icons.upload,
                    color: Colors.orangeAccent,
                    size: 30,
                  ),
                  tooltip: widget.localization.get('export_clip'),
                  onPressed: _exportLayout,
                ),
                const SizedBox(width: 10),
                IconButton(
                  icon: const Icon(
                    Icons.save,
                    color: Colors.greenAccent,
                    size: 30,
                  ),
                  tooltip: widget.localization.get('save'),
                  onPressed: _saveLayout,
                ),
              ],
            ),
          ),
          if (selected != null)
            EditorPropertiesPanel(
              element: selected,
              localization: widget.localization,
              copiedWidth: copiedWidth,
              copiedHeight: copiedHeight,
              onClose: () => setState(() => selectedElement = null),
              onChanged: () => setState(() {}),
              onCopySize: () {
                copiedWidth = selected.width;
                copiedHeight = selected.height;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(widget.localization.get('dim_copied')),
                    duration: const Duration(seconds: 1),
                  ),
                );
              },
              onPasteSize: () {
                if (copiedWidth != null && copiedHeight != null) {
                  setState(() {
                    selected.width = copiedWidth!;
                    selected.height = copiedHeight!;
                  });
                }
              },
              onDelete: () {
                setState(() {
                  uiElements.remove(selected);
                  selectedElement = null;
                });
              },
            ),
        ],
      ),
    ),
    );
  }
}
