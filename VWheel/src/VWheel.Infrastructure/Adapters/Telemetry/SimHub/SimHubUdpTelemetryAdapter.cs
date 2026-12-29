using System.Globalization;
using System.Net;
using System.Net.Sockets;
using System.Text;
using VWheel.Application.Ports.Outbound;
using VWheel.Domain.Models;

namespace VWheel.Infrastructure.Adapters.Telemetry.SimHub;

public sealed class SimHubUdpTelemetryAdapter : ITelemetryProviderPort
{
    public const int ListenPort = 11003;

    private UdpClient? _udpClient;
    private Thread? _thread;
    private volatile bool _isRunning;
    private bool _disposed;

    public string Name => "SimHub";

    public void Start(Action<TelemetryFrame> onFrameReceived)
    {
        if (_isRunning)
        {
            return;
        }

        try
        {
            _udpClient = new UdpClient(ListenPort);
            _isRunning = true;
            _thread = new Thread(() => ReceiveLoop(onFrameReceived))
            {
                IsBackground = true,
                Name = "VWheel.SimHubTelemetry"
            };
            _thread.Start();
        }
        catch
        {
            _isRunning = false;
            _udpClient?.Dispose();
            _udpClient = null;
        }
    }

    public void Stop()
    {
        _isRunning = false;
        UdpClient? client = Interlocked.Exchange(ref _udpClient, null);
        client?.Close();
        client?.Dispose();

        if (_thread != null && _thread.IsAlive)
        {
            _thread.Join(TimeSpan.FromMilliseconds(500));
        }

        _thread = null;
    }

    public void Dispose()
    {
        if (_disposed)
        {
            return;
        }

        _disposed = true;
        Stop();
    }

    internal static bool TryParseMessage(string msg, out TelemetryFrame frame)
    {
        frame = default;
        if (string.IsNullOrWhiteSpace(msg))
        {
            return false;
        }

        string[] parts = msg.Split(';');
        if (parts.Length < 3)
        {
            return false;
        }

        string gearStr = parts[0].Trim();
        if (!float.TryParse(parts[1], NumberStyles.Any, CultureInfo.InvariantCulture, out float rpm))
        {
            return false;
        }

        if (!float.TryParse(parts[2], NumberStyles.Any, CultureInfo.InvariantCulture, out float maxRpm) || maxRpm <= 0f)
        {
            maxRpm = 8000f;
        }

        float speedKmh = 0f;
        if (parts.Length >= 4)
        {
            float.TryParse(parts[3], NumberStyles.Any, CultureInfo.InvariantCulture, out speedKmh);
        }

        sbyte gear = gearStr.ToUpperInvariant() switch
        {
            "R" => -1,
            "N" => 0,
            _ => sbyte.TryParse(gearStr, NumberStyles.Integer, CultureInfo.InvariantCulture, out sbyte g)
                ? (sbyte)Math.Clamp((int)g, -1, 12)
                : (sbyte)0
        };

        ushort rpmClamped = (ushort)Math.Clamp(MathF.Round(rpm), 0f, ushort.MaxValue);
        ushort maxRpmClamped = (ushort)Math.Clamp(MathF.Round(maxRpm), 0f, ushort.MaxValue);
        ushort upshiftRpm = (ushort)Math.Clamp(MathF.Round(maxRpm * 0.96f), 0f, ushort.MaxValue);

        frame = new TelemetryFrame(
            Rpm: rpmClamped,
            MaxRpm: maxRpmClamped,
            UpshiftRpm: upshiftRpm,
            SpeedKmh: MathF.Max(0f, speedKmh),
            Gear: gear,
            FuelPercent: 0,
            StatusFlags: 0);
        return true;
    }

    private void ReceiveLoop(Action<TelemetryFrame> onFrameReceived)
    {
        IPEndPoint remoteEp = new(IPAddress.Any, 0);
        while (_isRunning)
        {
            UdpClient? client = _udpClient;
            if (client == null)
            {
                break;
            }

            try
            {
                byte[] data = client.Receive(ref remoteEp);
                string message = Encoding.UTF8.GetString(data);
                if (TryParseMessage(message, out TelemetryFrame frame))
                {
                    onFrameReceived(frame);
                }
            }
            catch (SocketException)
            {
                if (!_isRunning)
                {
                    break;
                }
            }
            catch (ObjectDisposedException)
            {
                break;
            }
        }
    }
}
