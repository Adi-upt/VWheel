import '../../domain/enums/connection_mode.dart';
import '../../domain/enums/sensor_mode.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/states/connection_state.dart';
import '../ports/discovery_port.dart';
import '../ports/storage_port.dart';
import 'localization_service.dart';

class MenuSessionService {
  MenuSessionService({
    required StoragePort storage,
    required DiscoveryPort discovery,
    required LocalizationService localization,
  })  : _storage = storage,
        _discovery = discovery,
        _localization = localization;

  final StoragePort _storage;
  final DiscoveryPort _discovery;
  final LocalizationService _localization;

  AppSettings _settings = const AppSettings();
  AppConnectionState _connectionState = const SearchingConnectionState();
  void Function()? _onChanged;

  AppSettings get settings => _settings;
  AppConnectionState get connectionState => _connectionState;

  Future<void> initialize(void Function() onChanged) async {
    _onChanged = onChanged;
    _settings = await _storage.loadSettings();
    _localization.setLanguage(_settings.language);

    if (_settings.isUsbMode) {
      _connectionState = const ReadyConnectionState(
        ip: '127.0.0.1',
        mode: ConnectionMode.usb,
      );
    } else {
      _connectionState = const SearchingConnectionState();
    }

    _onChanged?.call();

    await _discovery.start((discoveredIp) {
      if (_settings.isUsbMode) return;
      if (_connectionState.targetIp != discoveredIp) {
        _connectionState = ReadyConnectionState(
          ip: discoveredIp,
          mode: ConnectionMode.wifi,
        );
        _onChanged?.call();
      }
    });
  }

  Future<void> saveSettings({
    required bool isUsbMode,
    required String language,
    required SensorMode sensorMode,
  }) async {
    _settings = _settings.copyWith(
      isUsbMode: isUsbMode,
      language: language,
      sensorMode: sensorMode,
    );
    await _storage.saveSettings(_settings);
    _localization.setLanguage(language);

    if (isUsbMode) {
      _connectionState = const ReadyConnectionState(
        ip: '127.0.0.1',
        mode: ConnectionMode.usb,
      );
    } else {
      _connectionState = const SearchingConnectionState();
    }

    _onChanged?.call();
  }

  Future<void> changeSlot(int slot) async {
    _settings = _settings.copyWith(activeSlot: slot);
    await _storage.saveActiveSlot(slot);
    _onChanged?.call();
  }

  void dispose() {
    _discovery.stop();
    _onChanged = null;
  }
}
