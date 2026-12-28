using System.Diagnostics;
using VWheel.Application.Ports.Inbound;
using VWheel.Domain.Enums;
using VWheel.Domain.Models;
using WinFormsTimer = System.Windows.Forms.Timer;

namespace VWheel.Desktop.Forms;

public partial class MainForm : Form
{
    private const string VJoyConfExePath = @"C:\Program Files\vJoy\x64\vJoyConf.exe";

    private readonly IWheelServerUseCase _useCase;
    private readonly WinFormsTimer _uiTimer;
    private readonly NotifyIcon _trayIcon;
    private readonly ContextMenuStrip _trayMenu;
    private bool _isRealExit;
    private bool _isSyncingCalibrationUi;
    private string _lastRenderedText = string.Empty;

    public MainForm(IWheelServerUseCase useCase)
    {
        _useCase = useCase;
        InitializeComponent();

        Text = "VWheel Receiver - Server";
        Icon = LoadAppIcon();
        lblAbout.UseMnemonic = false;
        lblAbout.Cursor = Cursors.Hand;
        lblAbout.Click += LblAbout_Click;

        lblLangToggle.Cursor = Cursors.Hand;
        lblLangToggle.Click += LblLangToggle_Click;

        _trayMenu = new ContextMenuStrip();
        _trayMenu.Items.Add(_useCase.GetText("exit_app"), null, OnTrayExitClick);

        _trayIcon = new NotifyIcon
        {
            Text = "VWheel Server",
            Icon = Icon,
            ContextMenuStrip = _trayMenu,
            Visible = true
        };
        _trayIcon.MouseClick += TrayIcon_MouseClick;

        _uiTimer = new WinFormsTimer { Interval = 50 };
        _uiTimer.Tick += (_, _) => RefreshUiFromSnapshot();

        FormClosing += MainForm_FormClosing;
        LoadCalibrationIntoUi();
        UpdateStaticTexts();
    }

    private void LoadCalibrationIntoUi()
    {
        _isSyncingCalibrationUi = true;
        try
        {
            AxisCalibration cal = _useCase.GetCalibration();
            string rotText = MathF.Round(cal.MaxRotationDegrees).ToString("0");
            int idx = cmbRotation.Items.IndexOf(rotText);
            cmbRotation.SelectedIndex = idx >= 0 ? idx : cmbRotation.Items.IndexOf("360");

            decimal dz = Math.Clamp((decimal)cal.DeadzoneDegrees, numDeadzone.Minimum, numDeadzone.Maximum);
            numDeadzone.Value = dz;

            decimal gamma = Math.Clamp((decimal)cal.Gamma, numGamma.Minimum, numGamma.Maximum);
            numGamma.Value = gamma;
        }
        finally
        {
            _isSyncingCalibrationUi = false;
        }
    }

    private void CalibrationControl_Changed(object? sender, EventArgs e)
    {
        if (_isSyncingCalibrationUi)
        {
            return;
        }

        float rotation = float.TryParse(cmbRotation.SelectedItem?.ToString(), out float parsedRot)
            ? parsedRot
            : 360f;
        var updated = new AxisCalibration(
            MaxRotationDegrees: rotation,
            DeadzoneDegrees: (float)numDeadzone.Value,
            Gamma: (float)numGamma.Value);

        _useCase.UpdateCalibration(updated);
        RefreshUiFromSnapshot(force: true);
    }

    protected override void OnLoad(EventArgs e)
    {
        base.OnLoad(e);

        if (_useCase.CheckInitialSetupRequired() && File.Exists(VJoyConfExePath))
        {
            MessageBox.Show(
                _useCase.GetText("setup_req_msg"),
                _useCase.GetText("setup_req_title"),
                MessageBoxButtons.OK,
                MessageBoxIcon.Information);

            try
            {
                Process.Start(new ProcessStartInfo { FileName = VJoyConfExePath, UseShellExecute = true });
                _isRealExit = true;
                _trayIcon.Visible = false;
                _trayIcon.Dispose();
                Environment.Exit(0);
                return;
            }
            catch
            {
            }
        }

        StartServer();
        _uiTimer.Start();
    }

    private void StartServer()
    {
        if (!_useCase.Start(out string? errorKey) && errorKey != null)
        {
            MessageBox.Show(
                _useCase.GetText(errorKey),
                _useCase.GetText("hw_error"),
                MessageBoxButtons.OK,
                MessageBoxIcon.Error);
            return;
        }

        RefreshUiFromSnapshot(force: true);
    }

    private void RefreshUiFromSnapshot(bool force = false)
    {
        SessionSnapshot snapshot = _useCase.GetSnapshot();
        string ffbLine = _useCase.GetText(snapshot.HasFfbSupport ? "ffb_active" : "ffb_alert");
        if (snapshot.HasFfbSupport)
        {
            ffbLine = $"{ffbLine} ({snapshot.FfbPacketsSent} pkts | {snapshot.LastHapticSource}: {snapshot.LastFfbIntensity})";
        }
        string telemetryLine = string.IsNullOrEmpty(snapshot.ActiveTelemetrySource)
            ? _useCase.GetText("tel_wait")
            : $"{snapshot.ActiveTelemetrySource} ({FormatGear(snapshot.Telemetry.Gear)} | {snapshot.Telemetry.Rpm} RPM | {snapshot.Telemetry.SpeedKmh:F0} km/h)";

        AxisCalibration cal = _useCase.GetCalibration();
        string calLine = $"{_useCase.GetText("cal_line")}{cal.MaxRotationDegrees:F0}° | DZ {cal.DeadzoneDegrees:F1}° | γ {cal.Gamma:F2}";

        string text = snapshot.Status switch
        {
            SessionStatus.Connected =>
                $"{_useCase.GetText("telemetry")}\r\n\r\n" +
                $"{_useCase.GetText("link")}{snapshot.TransportMode} [{snapshot.RemoteEndpointLabel}]\r\n" +
                $"{_useCase.GetText("diag")}{snapshot.PacketsPerSecond} Hz | {snapshot.MaxPacketGapMs:F1} ms\r\n" +
                $"{calLine}\r\n" +
                $"{_useCase.GetText("tel_src")}{telemetryLine}\r\n\r\n" +
                $"{_useCase.GetText("steer")}{snapshot.Input.SteeringAngle:F2}°\r\n" +
                $"{_useCase.GetText("accel")}{snapshot.Input.Throttle}\r\n" +
                $"{_useCase.GetText("brake")}{snapshot.Input.Brake}\r\n" +
                $"{_useCase.GetText("clutch")}{snapshot.Input.Clutch}\r\n" +
                $"{_useCase.GetText("btns")}{Convert.ToString(snapshot.Input.Buttons, 2).PadLeft(32, '0')}\r\n\r\n" +
                ffbLine,
            SessionStatus.Disconnected =>
                $"{_useCase.GetText("disconnected")}\r\n\r\n" +
                $"{calLine}\r\n" +
                $"{_useCase.GetText("tel_src")}{telemetryLine}\r\n\r\n{ffbLine}",
            _ =>
                $"{_useCase.GetText("waiting")}\r\n\r\n" +
                $"{calLine}\r\n" +
                $"{_useCase.GetText("tel_src")}{telemetryLine}\r\n\r\n{ffbLine}"
        };

        if (force || !string.Equals(text, _lastRenderedText, StringComparison.Ordinal))
        {
            _lastRenderedText = text;
            txtLog.Text = text;
        }
    }

    private static string FormatGear(sbyte gear) => gear switch
    {
        < 0 => "R",
        0 => "N",
        _ => gear.ToString()
    };

    private void UpdateStaticTexts()
    {
        lblLangToggle.Text = _useCase.GetText("lang_toggle");
        lblLangToggle.Location = new Point(ClientSize.Width - lblLangToggle.Width - 20, 20);
        lblAbout.Text = _useCase.GetText("about");
        grpCalibration.Text = _useCase.GetText("cal_group");
        lblRotation.Text = _useCase.GetText("cal_lock");
        lblDeadzone.Text = _useCase.GetText("cal_dz");
        lblGamma.Text = _useCase.GetText("cal_gamma");
        lblCurveHint.Text = _useCase.GetText("cal_hint");

        if (_trayMenu.Items.Count > 0)
        {
            _trayMenu.Items[0].Text = _useCase.GetText("exit_app");
        }
    }

    private void BtnStart_Click(object? sender, EventArgs e) => StartServer();

    private void BtnClose_Click(object? sender, EventArgs e) => Close();

    private void LblLangToggle_Click(object? sender, EventArgs e)
    {
        _useCase.ToggleLanguage();
        UpdateStaticTexts();
        RefreshUiFromSnapshot(force: true);
    }

    private void LblAbout_Click(object? sender, EventArgs e)
    {
        try
        {
            Process.Start(new ProcessStartInfo { FileName = "https://x.com/ItsAdi916", UseShellExecute = true });
        }
        catch
        {
            MessageBox.Show(
                _useCase.GetText("browser_err"),
                _useCase.GetText("link_err"),
                MessageBoxButtons.OK,
                MessageBoxIcon.Information);
        }
    }

    private void OnTrayExitClick(object? sender, EventArgs e)
    {
        _isRealExit = true;
        System.Windows.Forms.Application.Exit();
    }

    private void TrayIcon_MouseClick(object? sender, MouseEventArgs e)
    {
        if (e.Button != MouseButtons.Left)
        {
            return;
        }

        Show();
        WindowState = FormWindowState.Normal;
        BringToFront();
        Activate();
    }

    private void MainForm_FormClosing(object? sender, FormClosingEventArgs e)
    {
        if (!_isRealExit)
        {
            e.Cancel = true;
            Hide();
            return;
        }

        _uiTimer.Stop();
        _uiTimer.Dispose();
        _useCase.Stop();

        _trayIcon.Visible = false;
        _trayIcon.Dispose();
        _trayMenu.Dispose();
    }

    private static Icon LoadAppIcon()
    {
        try
        {
            return Icon.ExtractAssociatedIcon(System.Windows.Forms.Application.ExecutablePath) ?? SystemIcons.Application;
        }
        catch
        {
            return SystemIcons.Application;
        }
    }
}
