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
      'searching': 'Searching for PC on Wi-Fi...',
      'usb_enabled': 'USB Mode Enabled',
      'target': 'Target: ',
      'selected_layout': 'Selected Layout',
      'start': 'START DRIVING',
      'edit': 'EDIT LAYOUT',
      'settings': 'Settings',
      'conn_settings': 'Connection Settings',
      'usb_mode': 'USB Mode',
      'adb_rec': 'ADB Reverse (Recommended)',
      'wifi_hint':
          'If using Wi-Fi, the IP will be detected automatically when starting the PC server.',
      'cancel': 'Cancel',
      'save': 'Save',
      'language': 'Language',
      'sensor_mode': 'Steering Sensor',
      'sensor_accel': 'Accelerometer (G-Sensor)',
      'sensor_gyro': 'Gyroscope (Smooth)',
      'sensor_fusion': 'Fusion (Recommended)',
      'button': 'Button',
      'pedal': 'Pedal',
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
      'version': 'Version 2.0-dev (Hexagonal)',
      'created_by': 'Created by',
      'feedback': 'Feedback & Support',
      'close': 'Close',
    },
    'es': {
      'searching': 'Buscando PC en la red Wi-Fi...',
      'usb_enabled': 'Modo USB Activado',
      'target': 'Destino: ',
      'selected_layout': 'Diseño Seleccionado',
      'start': 'INICIAR CONDUCCIÓN',
      'edit': 'EDITAR INTERFAZ',
      'settings': 'Configuración',
      'conn_settings': 'Configuración de Conexión',
      'usb_mode': 'Modo USB',
      'adb_rec': 'ADB Reverse (Recomendado)',
      'wifi_hint':
          'Si usas Wi-Fi, la IP se detectará automáticamente al iniciar el servidor en la PC.',
      'cancel': 'Cancelar',
      'save': 'Guardar',
      'language': 'Idioma',
      'sensor_mode': 'Sensor de Volante',
      'sensor_accel': 'Acelerómetro (Gravedad)',
      'sensor_gyro': 'Giroscopio (Suave)',
      'sensor_fusion': 'Fusión (Recomendado)',
      'button': 'Botón',
      'pedal': 'Pedal',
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
      'version': 'Versión 2.0-dev (Hexagonal)',
      'created_by': 'Creado por',
      'feedback': 'Feedback y Soporte',
      'close': 'Cerrar',
    },
  };
}
