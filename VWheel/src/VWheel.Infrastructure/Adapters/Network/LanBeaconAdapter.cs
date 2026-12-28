using System.Net;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using System.Text;
using VWheel.Application.Ports.Outbound;

namespace VWheel.Infrastructure.Adapters.Network;

public sealed class LanBeaconAdapter : IBeaconPort
{
    public const int BeaconPort = 11001;
    private static readonly byte[] BeaconPayload = Encoding.UTF8.GetBytes("VWHEEL_SERVER");
    private static readonly TimeSpan BroadcastInterval = TimeSpan.FromSeconds(2);

    private CancellationTokenSource? _cts;
    private Task? _task;
    private bool _disposed;

    public void Start()
    {
        if (_cts != null)
        {
            return;
        }

        _cts = new CancellationTokenSource();
        CancellationToken token = _cts.Token;
        _task = Task.Run(() => BroadcastLoop(token), token);
    }

    public void Stop()
    {
        if (_cts == null)
        {
            return;
        }

        _cts.Cancel();
        try
        {
            _task?.Wait(TimeSpan.FromMilliseconds(500));
        }
        catch (AggregateException)
        {
        }
        finally
        {
            _cts.Dispose();
            _cts = null;
            _task = null;
        }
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

    private static async Task BroadcastLoop(CancellationToken token)
    {
        var broadcastEndpoint = new IPEndPoint(IPAddress.Broadcast, BeaconPort);
        using var timer = new PeriodicTimer(BroadcastInterval);

        do
        {
            SendBeaconOnAllInterfaces(broadcastEndpoint);
        }
        while (!token.IsCancellationRequested && await WaitSafeAsync(timer, token).ConfigureAwait(false));
    }

    private static void SendBeaconOnAllInterfaces(IPEndPoint broadcastEndpoint)
    {
        try
        {
            NetworkInterface[] interfaces = NetworkInterface.GetAllNetworkInterfaces();
            foreach (NetworkInterface ni in interfaces)
            {
                if (ni.OperationalStatus != OperationalStatus.Up || ni.NetworkInterfaceType == NetworkInterfaceType.Loopback)
                {
                    continue;
                }

                foreach (UnicastIPAddressInformation ip in ni.GetIPProperties().UnicastAddresses)
                {
                    if (ip.Address.AddressFamily != AddressFamily.InterNetwork)
                    {
                        continue;
                    }

                    try
                    {
                        var localEp = new IPEndPoint(ip.Address, 0);
                        using var beacon = new UdpClient(localEp) { EnableBroadcast = true };
                        beacon.Send(BeaconPayload, BeaconPayload.Length, broadcastEndpoint);
                    }
                    catch
                    {
                    }
                }
            }
        }
        catch
        {
        }
    }

    private static async Task<bool> WaitSafeAsync(PeriodicTimer timer, CancellationToken token)
    {
        try
        {
            return await timer.WaitForNextTickAsync(token).ConfigureAwait(false);
        }
        catch (OperationCanceledException)
        {
            return false;
        }
    }
}
