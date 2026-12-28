using VWheel.Application.Ports.Outbound;

namespace VWheel.Infrastructure.Adapters.Persistence;

public sealed class InMemoryLocalizationAdapter : ILocalizationPort
{
    private static readonly Dictionary<string, Dictionary<string, string>> Strings = new()
    {
        ["en"] = new()
        {
            ["hw_error"] = "Hardware Error",
            ["vjoy_err"] = "The vJoy driver is not installed or is currently disabled in the system.",
            ["port_in_use_err"] = "Port 11000 is already in use. Close any other VWheel instance (check System Tray) and try again.",
            ["perm_title"] = "Permission Denied",
            ["admin_req"] = "Administrator privileges are required to auto-configure vJoy.",
            ["waiting"] = "=== SERVER STARTED ===\r\n\r\nWaiting for automatic mobile connection...\r\n(Wi-Fi UDP + USB ADB TCP listening on :11000)",
            ["disconnected"] = "=== VWHEEL INPUTS ===\r\n\r\nMobile disconnected.\r\nvJoy successfully released.\r\nWaiting for reconnection...",
            ["telemetry"] = "=== VWHEEL INPUTS ===",
            ["steer"] = "Steering (X Axis): ",
            ["accel"] = "Throttle (Y Axis): ",
            ["brake"] = "Brake (Z Axis):    ",
            ["clutch"] = "Clutch (Rx Axis):  ",
            ["btns"] = "Buttons (32-bit):  ",
            ["link"] = "Link:              ",
            ["diag"] = "Rate / Max Gap:    ",
            ["tel_src"] = "Telemetry Source:  ",
            ["tel_wait"] = "Waiting for RaceRoom / SimHub...",
            ["ffb_active"] = "[SYSTEM] Force Feedback: ACTIVE",
            ["ffb_alert"] = "[SYSTEM] ALERT: Driver does not report FFB. (Check vJoyConf)",
            ["lang_toggle"] = "[ Cambiar a Español ]",
            ["about"] = "VWheel Server v2.0-alpha.3 (.NET 9 Hexagonal)\nCreated by Adi\nFeedback & Support on X: @ItsAdi916",
            ["cal_group"] = "Steering Calibration",
            ["cal_lock"] = "Lock (°):",
            ["cal_dz"] = "Deadzone (°):",
            ["cal_gamma"] = "Gamma:",
            ["cal_hint"] = "1.0 = Linear",
            ["cal_line"] = "Calibration:       ",
            ["link_err"] = "Link Error",
            ["browser_err"] = "Could not open the browser. Find me on X as @ItsAdi916",
            ["exit_app"] = "Exit VWheel",
            ["setup_req_title"] = "Configuration Required",
            ["setup_req_msg"] = "VWheel requires an initial configuration to work properly.\n\n" +
                                "The vJoy configurator will open. Please:\n\n" +
                                "1. Set the number of buttons to 32.\n" +
                                "2. Check the 'Enable Effects' (Force Feedback) box.\n" +
                                "3. Click 'Apply'.\n\n" +
                                "Once done, close the server and open it again."
        },
        ["es"] = new()
        {
            ["hw_error"] = "Error de Hardware",
            ["vjoy_err"] = "El controlador vJoy no está instalado o se encuentra deshabilitado en el sistema.",
            ["port_in_use_err"] = "El puerto 11000 ya está en uso. Cierra cualquier otra instancia de VWheel (revisa la bandeja del sistema) e inténtalo de nuevo.",
            ["perm_title"] = "Permisos Denegados",
            ["admin_req"] = "Se requieren permisos de administrador para auto-configurar vJoy.",
            ["waiting"] = "=== SERVIDOR INICIADO ===\r\n\r\nEsperando conexión automática del celular...\r\n(Wi-Fi UDP + USB ADB TCP escuchando en :11000)",
            ["disconnected"] = "=== INPUTS VWHEEL ===\r\n\r\nCelular desconectado.\r\nvJoy liberado exitosamente.\r\nEsperando reconexión...",
            ["telemetry"] = "=== INPUTS VWHEEL ===",
            ["steer"] = "Dirección (Eje X): ",
            ["accel"] = "Acelerador (Eje Y): ",
            ["brake"] = "Freno (Eje Z):     ",
            ["clutch"] = "Embrague (Eje Rx): ",
            ["btns"] = "Botones (32 bits): ",
            ["link"] = "Enlace:            ",
            ["diag"] = "Tasa / Hueco Máx:  ",
            ["tel_src"] = "Telemetría:        ",
            ["tel_wait"] = "Esperando RaceRoom / SimHub...",
            ["ffb_active"] = "[SISTEMA] Force Feedback: ACTIVO",
            ["ffb_alert"] = "[SISTEMA] ALERTA: El driver no reporta FFB. (Revisa vJoyConf)",
            ["lang_toggle"] = "[ Switch to English ]",
            ["about"] = "VWheel Server v2.0-alpha.3 (.NET 9 Hexagonal)\nCreado por Adi\nFeedback y Soporte en X: @ItsAdi916",
            ["cal_group"] = "Calibración de Dirección",
            ["cal_lock"] = "Giro (°):",
            ["cal_dz"] = "Zona Muerta (°):",
            ["cal_gamma"] = "Curva Gamma:",
            ["cal_hint"] = "1.0 = Lineal",
            ["cal_line"] = "Calibración:       ",
            ["link_err"] = "Error de Enlace",
            ["browser_err"] = "No se pudo abrir el navegador. Búscame en X como @ItsAdi916",
            ["exit_app"] = "Salir de VWheel",
            ["setup_req_title"] = "Configuración Requerida",
            ["setup_req_msg"] = "VWheel requiere una configuración inicial para funcionar correctamente.\n\n" +
                                "Se abrirá el configurador de vJoy. Por favor:\n\n" +
                                "1. Pon los botones en 32.\n" +
                                "2. Marca la casilla 'Enable Effects' (Force Feedback).\n" +
                                "3. Haz clic en 'Apply'.\n\n" +
                                "Una vez hecho esto, cierra el servidor y vuélvelo a abrir."
        }
    };

    private string _currentLanguage = "en";

    public string CurrentLanguage => Volatile.Read(ref _currentLanguage);

    public void SetLanguage(string languageCode)
    {
        string normalized = string.Equals(languageCode, "es", StringComparison.OrdinalIgnoreCase) ? "es" : "en";
        Volatile.Write(ref _currentLanguage, normalized);
    }

    public string Get(string key)
    {
        string lang = CurrentLanguage;
        if (Strings.TryGetValue(lang, out Dictionary<string, string>? dict) && dict.TryGetValue(key, out string? value))
        {
            return value;
        }

        return key;
    }
}
