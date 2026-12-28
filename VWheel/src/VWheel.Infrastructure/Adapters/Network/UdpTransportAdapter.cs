using System.Net;
using System.Net.Sockets;
using VWheel.Application.Ports.Outbound;
using VWheel.Application.Protocol;

namespace VWheel.Infrastructure.Adapters.Network;

public sealed class UdpTransportAdapter : ITransportPort
{
    public const int ListenPort = 11000;
    public const int ClientOutboundPort = 11002;

    private UdpClient? _udpClient;
    private Thread? _receiveThread;
    private volatile bool _isRunning;
    private IPEndPoint? _activeClientEndpoint;
    private bool _disposed;

    public void Start(Action<ReadOnlyMemory<byte>, string> onDatagramReceived)
    {
        if (_isRunning)
        {
            return;
        }

        _udpClient = new UdpClient(ListenPort);
        _udpClient.Client.ReceiveBufferSize = 2048;
        _isRunning = true;

        _receiveThread = new Thread(() => ReceiveLoop(onDatagramReceived))
        {
            IsBackground = true,
            Priority = ThreadPriority.Highest,
            Name = "VWheel.UdpReceive"
        };
        _receiveThread.Start();
    }

    public void Stop()
    {
        _isRunning = false;
        Volatile.Write(ref _activeClientEndpoint, null);

        UdpClient? client = Interlocked.Exchange(ref _udpClient, null);
        client?.Close();
        client?.Dispose();

        if (_receiveThread != null && _receiveThread.IsAlive)
        {
            _receiveThread.Join(TimeSpan.FromMilliseconds(500));
        }

        _receiveThread = null;
    }

    public void SendToActiveClient(ReadOnlyMemory<byte> payload)
    {
        UdpClient? client = _udpClient;
        IPEndPoint? endpoint = Volatile.Read(ref _activeClientEndpoint);
        if (client == null || endpoint == null || !_isRunning)
        {
            return;
        }

        try
        {
            byte[] bytes = payload.ToArray();
            client.SendAsync(bytes, bytes.Length, endpoint);
        }
        catch
        {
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

    private void ReceiveLoop(Action<ReadOnlyMemory<byte>, string> onDatagramReceived)
    {
        byte[] buffer = new byte[VWheelPacketCodec.InputV1Size];
        EndPoint remoteEp = new IPEndPoint(IPAddress.Any, 0);

        while (_isRunning)
        {
            UdpClient? client = _udpClient;
            if (client == null)
            {
                break;
            }

            try
            {
                Socket socket = client.Client;
                int bytesRead = socket.ReceiveFrom(buffer, ref remoteEp);

                // Drain queued stale packets so only the most recent steering sample is applied.
                while (socket.Available >= VWheelPacketCodec.InputV1Size)
                {
                    bytesRead = socket.ReceiveFrom(buffer, ref remoteEp);
                }

                if (bytesRead != VWheelPacketCodec.InputV1Size)
                {
                    continue;
                }

                if (remoteEp is IPEndPoint ipEp)
                {
                    IPEndPoint? current = Volatile.Read(ref _activeClientEndpoint);
                    if (current == null || !current.Address.Equals(ipEp.Address))
                    {
                        Volatile.Write(ref _activeClientEndpoint, new IPEndPoint(ipEp.Address, ClientOutboundPort));
                    }

                    onDatagramReceived(buffer.AsMemory(0, bytesRead), ipEp.ToString());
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
