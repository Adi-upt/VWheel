import '../../domain/models/app_settings.dart';
import '../../domain/models/vwheel_element.dart';

abstract class StoragePort {
  Future<AppSettings> loadSettings();

  Future<void> saveSettings(AppSettings settings);

  Future<void> saveActiveSlot(int slot);

  Future<List<VWheelElement>> loadLayout(int slot);

  Future<void> saveLayout(int slot, List<VWheelElement> elements);
}
