class LocalizationService {
  LocalizationService({String initialLanguage = 'en'})
      : _currentLanguage = initialLanguage == 'es' ? 'es' : 'en';

  String _currentLanguage;
  final List<void Function(String language)> _listeners = [];

  String get currentLanguage => _currentLanguage;

  void addListener(void Function(String language) listener) {
    _listeners.add(listener);
  }

  void removeListener(void Function(String language) listener) {
    _listeners.remove(listener);
  }

  void setLanguage(String language) {
    final normalized = language == 'es' ? 'es' : 'en';
    if (_currentLanguage == normalized) return;
    _currentLanguage = normalized;
    for (final listener in List.of(_listeners)) {
      listener(normalized);
    }
  }

  String get(String key) {
    return _strings[_currentLanguage]?[key] ?? key;
  }

  static const Map<String, Map<String, String>> _strings = {
    'en': {
      'searching': 'Searching for PC (Wi-Fi / USB)...',
      'usb_enabled': 'Connected via USB (ADB TCP)',
      'wifi_enabled': 'Connected via Wi-Fi / LAN',
      'target': 'Target: ',
      'selected_layout': 'Selected Layout',
      'start': 'START DRIVING',
      'edit': 'EDIT LAYOUT',
      'settings': 'Settings',
      'conn_settings': 'Connection Settings',
      'conn_mode': 'Connection Mode',
      'conn_auto': 'Auto-detect (Recommended)',
      'conn_wifi': 'Wi-Fi / LAN Only (UDP)',
      'conn_usb': 'USB ADB Only (TCP)',
      'wifi_hint':
          'In Auto mode, VWheel detects USB (adb reverse) first and automatically falls back to Wi-Fi/LAN.',
      'cancel': 'Cancel',
      'save': 'Save',
      'language': 'Language',
      'sensor_mode': 'Steering Sensor',
      'sensor_3d': '3D Rotation (Recommended)',
      'sensor_accel': 'Accelerometer (G-Sensor)',
      'sensor_gyro': 'Gyroscope (Smooth)',
      'sensor_fusion': 'Fusion (Accel + Gyro)',
      'steering_lock': 'Steering Lock (Degrees)',
      'invert_steering': 'Invert Steering',
      'haptics_enabled': 'Vibration / Haptics',
      'haptic_gain': 'Vibration Strength',
      'launch_key': 'Launch Clutch Key',
      'launch_key_none': 'Disabled',
      'launch_key_vol_down': 'Volume Down (Auto Bite)',
      'launch_key_vol_up': 'Volume Up (Auto Bite)',
      'bite_point': 'Bite Point',
      'launch_release': 'Auto Release',
      'launch_panel_title': 'Launch Control (Bite Point)',
      'vol_down_short': 'Vol-',
      'vol_up_short': 'Vol+',
      'off_short': 'Off',
      'recenter': 'Center',
      'recenter_need_level': 'Hold phone horizontal (0°) to center',
      'recenter_done': 'Wheel centered at 0°',
      'button': 'Button',
      'pedal': 'Pedal',
      'telemetry': 'Telemetry',
      'editing_slot': 'Editing Slot ',
      'import_json': 'Import JSON',
      'export_clip': 'Export to Clipboard',
      'saved_slot': 'Saved to Slot ',
      'copied': 'Code copied to clipboard',
      'paste_json': 'Paste JSON code here',
      'import': 'Import',
      'invalid_json': 'Invalid JSON code',
      'properties': 'Properties',
      'display_text': 'Display Text',
      'copy_size': 'Copy Size',
      'paste': 'Paste',
      'dim_copied': 'Dimensions copied',
      'width': 'Width',
      'height': 'Height',
      'pos_x': 'Pos X',
      'pos_y': 'Pos Y',
      'mapping': 'Mapping (Binding)',
      'vjoy_btn': 'vJoy Button ',
      'y_axis': 'Y Axis (Throttle)',
      'z_axis': 'Z Axis (Brake)',
      'rx_axis': 'RX Axis (Clutch)',
      'delete': 'Delete Element',
      'exit_driving': 'Exit Driving',
      'exit_msg': 'Are you sure you want to exit and stop transmitting?',
      'exit': 'Exit',
      'about': 'About VWheel',
      'version': 'Version 2.0-alpha.5 (Auto Bite-Point Launch)',
      'created_by': 'Created by',
      'feedback': 'Feedback & Support',
      'close': 'Close',
    },
    'es': {
      'searching': 'Buscando PC (Wi-Fi / USB)...',
      'usb_enabled': 'Conectado por USB (ADB TCP)',
      'wifi_enabled': 'Conectado por Wi-Fi / LAN',
      'target': 'Destino: ',
      'selected_layout': 'Diseño Seleccionado',
      'start': 'INICIAR CONDUCCIÓN',
      'edit': 'EDITAR INTERFAZ',
      'settings': 'Configuración',
      'conn_settings': 'Configuración de Conexión',
      'conn_mode': 'Modo de Conexión',
      'conn_auto': 'Automático (Recomendado)',
      'conn_wifi': 'Solo Wi-Fi / LAN (UDP)',
      'conn_usb': 'Solo USB ADB (TCP)',
      'wifi_hint':
          'En modo Automático, VWheel detecta primero USB (adb reverse) y usa Wi-Fi/LAN automáticamente si no hay cable.',
      'cancel': 'Cancelar',
      'save': 'Guardar',
      'language': 'Idioma',
      'sensor_mode': 'Sensor de Volante',
      'sensor_3d': 'Rotación 3D (Recomendado)',
      'sensor_accel': 'Acelerómetro (Gravedad)',
      'sensor_gyro': 'Giroscopio (Suave)',
      'sensor_fusion': 'Fusión (Acel. + Giro.)',
      'steering_lock': 'Ángulo de Giro (Grados)',
      'invert_steering': 'Invertir Dirección',
      'haptics_enabled': 'Vibración / Háptica',
      'haptic_gain': 'Intensidad de Vibración',
      'launch_key': 'Botón de Salida (Embrague)',
      'launch_key_none': 'Desactivado',
      'launch_key_vol_down': 'Bajar Volumen (Mordida Auto)',
      'launch_key_vol_up': 'Subir Volumen (Mordida Auto)',
      'bite_point': 'Punto de Mordida',
      'launch_release': 'Liberación Auto',
      'launch_panel_title': 'Salida (Punto de Mordida)',
      'vol_down_short': 'Vol-',
      'vol_up_short': 'Vol+',
      'off_short': 'Off',
      'recenter': 'Centrar',
      'recenter_need_level': 'Pon el celular horizontal (0°) para centrar',
      'recenter_done': 'Volante centrado en 0°',
      'button': 'Botón',
      'pedal': 'Pedal',
      'telemetry': 'Telemetría',
      'editing_slot': 'Editando Slot ',
      'import_json': 'Importar JSON',
      'export_clip': 'Exportar a Portapapeles',
      'saved_slot': 'Guardado en Slot ',
      'copied': 'Código copiado al portapapeles',
      'paste_json': 'Pega el código JSON aquí',
      'import': 'Importar',
      'invalid_json': 'Código JSON inválido',
      'properties': 'Propiedades',
      'display_text': 'Texto a mostrar',
      'copy_size': 'Copiar Tam.',
      'paste': 'Pegar',
      'dim_copied': 'Dimensiones copiadas',
      'width': 'Ancho',
      'height': 'Alto',
      'pos_x': 'Pos X',
      'pos_y': 'Pos Y',
      'mapping': 'Mapeo (Binding)',
      'vjoy_btn': 'Botón vJoy ',
      'y_axis': 'Eje Y (Acelerador)',
      'z_axis': 'Eje Z (Freno)',
      'rx_axis': 'Eje RX (Embrague)',
      'delete': 'Eliminar Elemento',
      'exit_driving': 'Salir de Conducción',
      'exit_msg':
          '¿Estás seguro de que deseas salir y detener la transmisión?',
      'exit': 'Salir',
      'about': 'Acerca de VWheel',
      'version': 'Versión 2.0-alpha.5 (Salida Punto de Mordida)',
      'created_by': 'Creado por',
      'feedback': 'Feedback y Soporte',
      'close': 'Cerrar',
    },
  };
}
