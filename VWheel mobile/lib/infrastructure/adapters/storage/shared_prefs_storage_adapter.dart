import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../application/ports/storage_port.dart';
import '../../../domain/enums/connection_mode.dart';
import '../../../domain/enums/launch_trigger_key.dart';
import '../../../domain/enums/sensor_mode.dart';
import '../../../domain/models/app_settings.dart';
import '../../../domain/models/vwheel_element.dart';

class SharedPrefsStorageAdapter implements StoragePort {
  static const String _keyLang = 'vwheel_lang';
  static const String _keyLegacyUsb = 'vwheel_usb';
  static const String _keyConnMode = 'vwheel_conn_mode';
  static const String _keyActiveSlot = 'vwheel_active_slot';
  static const String _keySensorMode = 'vwheel_sensor_mode';
  static const String _keyMaxRotation = 'vwheel_max_rotation';
  static const String _keyInvertSteering = 'vwheel_invert_steering';
  static const String _keyHapticsEnabled = 'vwheel_haptics_enabled';
  static const String _keyHapticGain = 'vwheel_haptic_gain';
  static const String _keyLaunchTriggerKey = 'vwheel_launch_key';
  static const String _keyBitePoint = 'vwheel_bite_point';
  static const String _keyLaunchReleaseMs = 'vwheel_launch_release_ms';
  static String _layoutKey(int slot) => 'vwheel_layout_$slot';

  @override
  Future<AppSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final savedMode = prefs.getString(_keyConnMode);
    final legacyUsb = prefs.getBool(_keyLegacyUsb) ?? false;
    final connectionMode = savedMode != null
        ? ConnectionMode.fromCode(savedMode)
        : (legacyUsb ? ConnectionMode.usb : ConnectionMode.auto);

    return AppSettings(
      language: prefs.getString(_keyLang) ?? 'en',
      connectionMode: connectionMode,
      activeSlot: prefs.getInt(_keyActiveSlot) ?? 1,
      sensorMode: SensorMode.fromCode(
        prefs.getInt(_keySensorMode) ?? SensorMode.gameRotation3d.code,
      ),
      maxRotationDegrees: prefs.getDouble(_keyMaxRotation) ?? 360.0,
      invertSteering: prefs.getBool(_keyInvertSteering) ?? false,
      hapticsEnabled: prefs.getBool(_keyHapticsEnabled) ?? true,
      hapticGain: (prefs.getDouble(_keyHapticGain) ?? 1.0).clamp(0.4, 1.25),
      launchTriggerKey:
          LaunchTriggerKey.fromCode(prefs.getString(_keyLaunchTriggerKey)),
      bitePointPercent: (prefs.getDouble(_keyBitePoint) ?? 0.55).clamp(0.20, 0.85),
      launchReleaseMs: (prefs.getInt(_keyLaunchReleaseMs) ?? 700).clamp(200, 2000),
    );
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyConnMode, settings.connectionMode.code);
    await prefs.setBool(
      _keyLegacyUsb,
      settings.connectionMode == ConnectionMode.usb,
    );
    await prefs.setString(_keyLang, settings.language);
    await prefs.setInt(_keySensorMode, settings.sensorMode.code);
    await prefs.setDouble(_keyMaxRotation, settings.maxRotationDegrees);
    await prefs.setBool(_keyInvertSteering, settings.invertSteering);
    await prefs.setBool(_keyHapticsEnabled, settings.hapticsEnabled);
    await prefs.setDouble(
      _keyHapticGain,
      settings.hapticGain.clamp(0.4, 1.25),
    );
    await prefs.setString(_keyLaunchTriggerKey, settings.launchTriggerKey.code);
    await prefs.setDouble(
      _keyBitePoint,
      settings.bitePointPercent.clamp(0.20, 0.85),
    );
    await prefs.setInt(
      _keyLaunchReleaseMs,
      settings.launchReleaseMs.clamp(200, 2000),
    );
  }

  @override
  Future<void> saveActiveSlot(int slot) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyActiveSlot, slot);
  }

  @override
  Future<List<VWheelElement>> loadLayout(int slot) async {
    final prefs = await SharedPreferences.getInstance();
    final rawJson = prefs.getString(_layoutKey(slot));
    if (rawJson == null) return [];

    try {
      final decoded = jsonDecode(rawJson) as List<dynamic>;
      return decoded
          .map((item) => VWheelElement.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('Error loading layout JSON: $e');
      return [];
    }
  }

  @override
  Future<void> saveLayout(int slot, List<VWheelElement> elements) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonLayout = jsonEncode(elements.map((e) => e.toJson()).toList());
    await prefs.setString(_layoutKey(slot), jsonLayout);
  }
}
