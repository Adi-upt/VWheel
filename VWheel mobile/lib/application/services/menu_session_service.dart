import 'dart:async';

import '../../domain/enums/connection_mode.dart';
import '../../domain/enums/launch_trigger_key.dart';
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
  Timer? _usbProbeTimer;
  String? _lastWifiIp;
  bool _isDisposed = false;
  bool _isPaused = false;
  void Function()? _onChanged;

  AppSettings get settings => _settings;
  AppConnectionState get connectionState => _connectionState;

  Future<void> initialize(void Function() onChanged) async {
    _isDisposed = false;
    _isPaused = false;
    _onChanged = onChanged;
    _settings = await _storage.loadSettings();
    if (_isDisposed) return;

    _localization.setLanguage(_settings.language);
    _applyModeInitialState();
    _onChanged?.call();

    await _startDiscoveryLoops();
  }

  void pauseDiscovery() {
    _isPaused = true;
    _usbProbeTimer?.cancel();
    _usbProbeTimer = null;
    _discovery.stop();
  }

  Future<void> resumeDiscovery() async {
    if (_isDisposed || !_isPaused) return;
    _isPaused = false;
    await _startDiscoveryLoops();
  }

  Future<void> saveSettings({
    required ConnectionMode connectionMode,
    required String language,
    required SensorMode sensorMode,
    required double maxRotationDegrees,
    required bool invertSteering,
    required bool hapticsEnabled,
    required double hapticGain,
    required LaunchTriggerKey launchTriggerKey,
    required double bitePointPercent,
    required int launchReleaseMs,
  }) async {
    _settings = _settings.copyWith(
      connectionMode: connectionMode,
      language: language,
      sensorMode: sensorMode,
      maxRotationDegrees: maxRotationDegrees,
      invertSteering: invertSteering,
      hapticsEnabled: hapticsEnabled,
      hapticGain: hapticGain,
      launchTriggerKey: launchTriggerKey,
      bitePointPercent: bitePointPercent,
      launchReleaseMs: launchReleaseMs,
    );
    await _storage.saveSettings(_settings);
    if (_isDisposed) return;

    _localization.setLanguage(language);
    _applyModeInitialState();
    _onChanged?.call();

    if (!_isPaused) {
      await _probeUsbIfNeeded();
    }
  }

  Future<void> changeSlot(int slot) async {
    _settings = _settings.copyWith(activeSlot: slot);
    await _storage.saveActiveSlot(slot);
    if (_isDisposed) return;
    _onChanged?.call();
  }

  void dispose() {
    _isDisposed = true;
    _isPaused = true;
    _usbProbeTimer?.cancel();
    _usbProbeTimer = null;
    _discovery.stop();
    _onChanged = null;
  }

  Future<void> _startDiscoveryLoops() async {
    await _discovery.start((discoveredIp) {
      if (_isDisposed || _isPaused) return;
      _lastWifiIp = discoveredIp;
      if (_settings.connectionMode == ConnectionMode.usb) return;
      if (_connectionState.mode == ConnectionMode.usb &&
          _connectionState.isReady) {
        return;
      }

      if (_connectionState.targetIp != discoveredIp ||
          _connectionState.mode != ConnectionMode.wifi) {
        _connectionState = ReadyConnectionState(
          ip: discoveredIp,
          mode: ConnectionMode.wifi,
        );
        _onChanged?.call();
      }
    });
    if (_isDisposed || _isPaused) {
      _discovery.stop();
      return;
    }

    await _probeUsbIfNeeded();
    if (_isDisposed || _isPaused) return;

    _usbProbeTimer?.cancel();
    _usbProbeTimer = Timer.periodic(
      const Duration(milliseconds: 1500),
      (_) => _probeUsbIfNeeded(),
    );
  }

  void _applyModeInitialState() {
    if (_settings.connectionMode == ConnectionMode.usb) {
      _connectionState = const ReadyConnectionState(
        ip: '127.0.0.1',
        mode: ConnectionMode.usb,
      );
    } else if (_settings.connectionMode == ConnectionMode.wifi &&
        _lastWifiIp != null) {
      _connectionState = ReadyConnectionState(
        ip: _lastWifiIp!,
        mode: ConnectionMode.wifi,
      );
    } else {
      _connectionState = const SearchingConnectionState();
    }
  }

  Future<void> _probeUsbIfNeeded() async {
    if (_isDisposed ||
        _isPaused ||
        _settings.connectionMode == ConnectionMode.wifi) {
      return;
    }

    final usbReady = await _discovery.probeUsbAdb();
    if (_isDisposed || _isPaused) return;

    if (usbReady) {
      if (_connectionState.mode != ConnectionMode.usb ||
          !_connectionState.isReady) {
        _connectionState = const ReadyConnectionState(
          ip: '127.0.0.1',
          mode: ConnectionMode.usb,
        );
        _onChanged?.call();
      }
      return;
    }

    if (_settings.connectionMode == ConnectionMode.auto &&
        _connectionState.mode == ConnectionMode.usb) {
      if (_lastWifiIp != null) {
        _connectionState = ReadyConnectionState(
          ip: _lastWifiIp!,
          mode: ConnectionMode.wifi,
        );
      } else {
        _connectionState = const SearchingConnectionState();
      }
      _onChanged?.call();
    }
  }
}
